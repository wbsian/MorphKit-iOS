// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <sys/utsname.h>
#import <sys/sysctl.h>
#import <dlfcn.h>
#import <string.h>
#import <errno.h>
#import <stdint.h>
#import <substrate.h>
#import "MKConfig.h"

#if defined(__arm64__) || defined(__aarch64__)
#if __has_feature(ptrauth_calls)
#import <ptrauth.h>
#endif

static inline void *MKStripPtr(void *ptr) {
#if __has_feature(ptrauth_calls)
    return ptrauth_strip(ptr, ptrauth_key_function_pointer);
#else
    return ptr;
#endif
}

static inline void *MKSignFuncPtr(void *ptr) {
#if __has_feature(ptrauth_calls)
    return ptrauth_sign_unauthenticated(ptr, ptrauth_key_function_pointer, 0);
#else
    return ptr;
#endif
}

static inline BOOL MKIsArm64UncondBranch(uint32_t insn) {
    return (insn & 0xFC000000U) == 0x14000000U;
}

static inline BOOL MKIsArm64RegBranchOrRet(uint32_t insn) {
    uint32_t hi = insn & 0xFFFF0000U;
    return hi == 0xD61F0000U || hi == 0xD71F0000U || hi == 0xD65F0000U;
}

static inline BOOL MKIsArm64Brk(uint32_t insn) {
    return (insn & 0xFFE0001FU) == 0xD4200000U;
}

static inline BOOL MKIsArm64ZeroX1OrW1(uint32_t insn) {
    return insn == 0xAA1F03E1U || insn == 0xD2800001U ||
           insn == 0x2A1F03E1U || insn == 0x52800001U;
}

static inline void *MKDecodeArm64BranchTarget(const uint32_t *branchInsnPtr) {
    uint32_t insn = *branchInsnPtr;
    int32_t imm26 = (int32_t)(insn & 0x03FFFFFFU);
    if (imm26 & 0x02000000) {
        imm26 |= (int32_t)0xFC000000U;
    }
    uintptr_t target = (uintptr_t)branchInsnPtr + (intptr_t)((int64_t)imm26 << 2);
    return (void *)target;
}

// ElleKit falls back to a `brk #1` Mach exception hook when a function is shorter
// than 16 bytes (such as MGCopyAnswer's 8-byte stub). Apps with KSCrash / custom
// Mach exception handlers intercept EXC_BREAKPOINT and terminate on `brk #1`.
static BOOL MKIsSafeForInlineHook(void *func) {
    if (!func) return NO;
    const uint32_t *insns = (const uint32_t *)MKStripPtr(func);
    for (int i = 0; i < 4; i++) {
        uint32_t insn = insns[i];
        if (MKIsArm64Brk(insn)) return NO;
        if (i < 3 && (MKIsArm64UncondBranch(insn) || MKIsArm64RegBranchOrRet(insn))) {
            return NO;
        }
    }
    return YES;
}

static void *MKResolveMGCopyAnswerInternal(void *mgCopyAnswerSym) {
    if (!mgCopyAnswerSym) return NULL;
    const uint32_t *insns = (const uint32_t *)MKStripPtr(mgCopyAnswerSym);
    int idx = 0;
    if (insns[idx] == 0xD503237FU || (insns[idx] & 0xFFFFFF3FU) == 0xD503241FU) {
        idx++;
    }
    if (MKIsArm64ZeroX1OrW1(insns[idx]) && MKIsArm64UncondBranch(insns[idx + 1])) {
        void *target = MKDecodeArm64BranchTarget(&insns[idx + 1]);
        return MKSignFuncPtr(target);
    }
    return NULL;
}
#else
static BOOL MKIsSafeForInlineHook(void *func) {
    return func != NULL;
}
static void *MKResolveMGCopyAnswerInternal(void *mgCopyAnswerSym) {
    return NULL;
}
#endif

typedef struct {
    char machine[128];
    char hwModel[128];
    char buildVersion[64];
    char systemVersion[64];
    char productName[32];
    char deviceName[128];
    uint64_t memBytes;
    int32_t cpuCores;
    BOOL spoofRuntimeOSVersion;
} MKCProfile;

static MKDeviceProfile *gProfile = nil;
static MKCProfile gCProfile;
static BOOL gCProfileReady = NO;
static NSOperatingSystemVersion gFakeOSVersion = {0, 0, 0};
static BOOL gHasFakeOSVersion = NO;
static NSUUID *gFakeIDFV = nil;
static NSUUID *gFakeIDFA = nil;
static NSLocale *gFakeLocale = nil;
static CFLocaleRef gFakeCFLocale = NULL;
static NSArray<NSString *> *gFakePreferredLanguages = nil;
static NSTimeZone *gFakeTimeZone = nil;

static BOOL MKParseOSVersion(NSString *versionString, NSOperatingSystemVersion *outVer) {
    if (versionString.length == 0 || !outVer) return NO;
    NSArray<NSString *> *parts = [versionString componentsSeparatedByString:@"."];
    if (parts.count == 0) return NO;
    NSOperatingSystemVersion ver = {0, 0, 0};
    ver.majorVersion = [parts[0] integerValue];
    if (ver.majorVersion <= 0) return NO;
    if (parts.count > 1) ver.minorVersion = MAX(0, [parts[1] integerValue]);
    if (parts.count > 2) ver.patchVersion = MAX(0, [parts[2] integerValue]);
    *outVer = ver;
    return YES;
}

static NSComparisonResult MKCompareOSVersion(NSOperatingSystemVersion a, NSOperatingSystemVersion b) {
    if (a.majorVersion != b.majorVersion) return a.majorVersion < b.majorVersion ? NSOrderedAscending : NSOrderedDescending;
    if (a.minorVersion != b.minorVersion) return a.minorVersion < b.minorVersion ? NSOrderedAscending : NSOrderedDescending;
    if (a.patchVersion != b.patchVersion) return a.patchVersion < b.patchVersion ? NSOrderedAscending : NSOrderedDescending;
    return NSOrderedSame;
}

static void MKCopyNSStringToBuf(NSString *str, char *dst, size_t dstSize) {
    if (!dst || dstSize == 0) return;
    dst[0] = '\0';
    if (str.length == 0) return;
    const char *utf8 = str.UTF8String;
    if (utf8) strlcpy(dst, utf8, dstSize);
}

// ---------------- Objective-C Hooks ----------------

%group MKObjCHooks

%hook UIDevice

- (NSString *)model {
    return gProfile.deviceModel.length > 0 ? gProfile.deviceModel : %orig;
}

- (NSString *)localizedModel {
    return gProfile.deviceModel.length > 0 ? gProfile.deviceModel : %orig;
}

- (NSString *)systemVersion {
    return gProfile.systemVersion.length > 0 ? gProfile.systemVersion : %orig;
}

- (NSString *)name {
    return gProfile.deviceName.length > 0 ? gProfile.deviceName : %orig;
}

- (NSUUID *)identifierForVendor {
    return gFakeIDFV ?: %orig;
}

%end

%hook NSProcessInfo

- (NSString *)operatingSystemVersionString {
    if (gProfile.systemVersion.length > 0 && gProfile.buildVersion.length > 0) {
        return [NSString stringWithFormat:@"Version %@ (Build %@)",
                gProfile.systemVersion, gProfile.buildVersion];
    }
    return %orig;
}

- (NSOperatingSystemVersion)operatingSystemVersion {
    // Never elevate above the host OS version so @available / #available checks do not invoke missing APIs.
    if (gHasFakeOSVersion && gCProfile.spoofRuntimeOSVersion) {
        return gFakeOSVersion;
    }
    return %orig;
}

- (unsigned long long)physicalMemory {
    if (gCProfile.memBytes > 0) {
        return (unsigned long long)gCProfile.memBytes;
    }
    return %orig;
}

- (NSUInteger)processorCount {
    return gCProfile.cpuCores > 0 ? (NSUInteger)gCProfile.cpuCores : %orig;
}

- (NSUInteger)activeProcessorCount {
    return gCProfile.cpuCores > 0 ? (NSUInteger)gCProfile.cpuCores : %orig;
}

%end

%hook UIScreen

- (CGFloat)scale {
    return gProfile.screenScale > 0.0 ? (CGFloat)gProfile.screenScale : %orig;
}

- (CGFloat)nativeScale {
    return gProfile.screenScale > 0.0 ? (CGFloat)gProfile.screenScale : %orig;
}

%end

%hook NSLocale

+ (NSLocale *)currentLocale {
    return gFakeLocale ?: %orig;
}

+ (NSLocale *)autoupdatingCurrentLocale {
    return gFakeLocale ?: %orig;
}

+ (NSArray<NSString *> *)preferredLanguages {
    return gFakePreferredLanguages ?: %orig;
}

%end

%hook NSTimeZone

+ (NSTimeZone *)localTimeZone {
    return gFakeTimeZone ?: %orig;
}

+ (NSTimeZone *)systemTimeZone {
    return gFakeTimeZone ?: %orig;
}

+ (NSTimeZone *)defaultTimeZone {
    return gFakeTimeZone ?: %orig;
}

%end

%hook ASIdentifierManager

- (NSUUID *)advertisingIdentifier {
    return gFakeIDFA ?: %orig;
}

%end

%hook CTCarrier

- (NSString *)carrierName {
    return gProfile.carrierName.length > 0 ? gProfile.carrierName : %orig;
}

- (NSString *)mobileCountryCode {
    return gProfile.carrierMCC.length > 0 ? gProfile.carrierMCC : %orig;
}

- (NSString *)mobileNetworkCode {
    return gProfile.carrierMNC.length > 0 ? gProfile.carrierMNC : %orig;
}

- (NSString *)isoCountryCode {
    return gProfile.carrierISO.length > 0 ? gProfile.carrierISO : %orig;
}

%end

%end

// ---------------- C-Level Helpers & Hooks (Zero ObjC Calls) ----------------

static int writeSysctlCString(const char *cstr, void *oldp, size_t *oldlenp) {
    if (!cstr || cstr[0] == '\0') return -1;
    size_t needed = strlen(cstr) + 1;
    if (oldp == NULL) {
        if (oldlenp) *oldlenp = needed;
        return 0;
    }
    if (!oldlenp) {
        errno = EINVAL;
        return -1;
    }
    if (*oldlenp < needed) {
        *oldlenp = needed;
        errno = ENOMEM;
        return -1;
    }
    memcpy(oldp, cstr, needed);
    *oldlenp = needed;
    return 0;
}

static int writeSysctlU64(uint64_t val, void *oldp, size_t *oldlenp) {
    if (oldp == NULL) {
        if (oldlenp) *oldlenp = sizeof(uint64_t);
        return 0;
    }
    if (!oldlenp) {
        errno = EINVAL;
        return -1;
    }
    if (*oldlenp < sizeof(uint64_t)) {
        *oldlenp = sizeof(uint64_t);
        errno = ENOMEM;
        return -1;
    }
    memcpy(oldp, &val, sizeof(uint64_t));
    *oldlenp = sizeof(uint64_t);
    return 0;
}

static int writeSysctlI32(int32_t val, void *oldp, size_t *oldlenp) {
    if (oldp == NULL) {
        if (oldlenp) *oldlenp = sizeof(int32_t);
        return 0;
    }
    if (!oldlenp) {
        errno = EINVAL;
        return -1;
    }
    if (*oldlenp < sizeof(int32_t)) {
        *oldlenp = sizeof(int32_t);
        errno = ENOMEM;
        return -1;
    }
    memcpy(oldp, &val, sizeof(int32_t));
    *oldlenp = sizeof(int32_t);
    return 0;
}

static int (*orig_uname)(struct utsname *);
static int hooked_uname(struct utsname *buf) {
    if (!orig_uname) return -1;
    int ret = orig_uname(buf);
    if (ret == 0 && buf != NULL && gCProfileReady && gCProfile.machine[0] != '\0') {
        strlcpy(buf->machine, gCProfile.machine, sizeof(buf->machine));
    }
    return ret;
}

static int (*orig_sysctl)(int *, u_int, void *, size_t *, void *, size_t);
static int hooked_sysctl(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name != NULL && namelen >= 2 && gCProfileReady && newp == NULL) {
        if (name[0] == CTL_HW) {
            if (name[1] == HW_MACHINE && gCProfile.machine[0] != '\0') {
                return writeSysctlCString(gCProfile.machine, oldp, oldlenp);
            } else if (name[1] == HW_MODEL && gCProfile.hwModel[0] != '\0') {
                return writeSysctlCString(gCProfile.hwModel, oldp, oldlenp);
            } else if (name[1] == HW_MEMSIZE && gCProfile.memBytes > 0) {
                return writeSysctlU64(gCProfile.memBytes, oldp, oldlenp);
            } else if ((name[1] == HW_NCPU
#ifdef HW_AVAILCPU
                        || name[1] == HW_AVAILCPU
#endif
                        ) && gCProfile.cpuCores > 0) {
                return writeSysctlI32(gCProfile.cpuCores, oldp, oldlenp);
            }
        } else if (name[0] == CTL_KERN) {
            if (name[1] == KERN_OSVERSION && gCProfile.buildVersion[0] != '\0') {
                return writeSysctlCString(gCProfile.buildVersion, oldp, oldlenp);
            }
        }
    }
    return orig_sysctl ? orig_sysctl(name, namelen, oldp, oldlenp, newp, newlen) : -1;
}

static int (*orig_sysctlbyname)(const char *, void *, size_t *, void *, size_t);
static int hooked_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name != NULL && gCProfileReady && newp == NULL) {
        if ((strcmp(name, "hw.memsize") == 0 ||
             strcmp(name, "hw.memsize_usable") == 0) &&
            gCProfile.memBytes > 0) {
            return writeSysctlU64(gCProfile.memBytes, oldp, oldlenp);
        }
        if ((strcmp(name, "hw.ncpu") == 0 ||
             strcmp(name, "hw.activecpu") == 0 ||
             strcmp(name, "hw.physicalcpu") == 0 ||
             strcmp(name, "hw.logicalcpu") == 0) &&
            gCProfile.cpuCores > 0) {
            return writeSysctlI32(gCProfile.cpuCores, oldp, oldlenp);
        }

        const char *replacement = NULL;
        if (strcmp(name, "hw.machine") == 0) {
            replacement = gCProfile.machine;
        } else if (strcmp(name, "hw.model") == 0 || strcmp(name, "hw.targettype") == 0) {
            replacement = gCProfile.hwModel;
        } else if (strcmp(name, "kern.osversion") == 0) {
            replacement = gCProfile.buildVersion;
        } else if (strcmp(name, "kern.osproductversion") == 0 && gCProfile.spoofRuntimeOSVersion) {
            replacement = gCProfile.systemVersion;
        }

        if (replacement && replacement[0] != '\0') {
            return writeSysctlCString(replacement, oldp, oldlenp);
        }
    }
    return orig_sysctlbyname ? orig_sysctlbyname(name, oldp, oldlenp, newp, newlen) : -1;
}

static CFTypeRef MKSpoofMGProperty(CFStringRef property) {
    if (property != NULL && gCProfileReady) {
        const char *replacement = NULL;
        if (CFEqual(property, CFSTR("ProductType")) && gCProfile.machine[0] != '\0') {
            replacement = gCProfile.machine;
        } else if (CFEqual(property, CFSTR("HardwareModel")) && gCProfile.hwModel[0] != '\0') {
            replacement = gCProfile.hwModel;
        } else if (CFEqual(property, CFSTR("ProductName")) && gCProfile.productName[0] != '\0') {
            replacement = gCProfile.productName;
        } else if (CFEqual(property, CFSTR("ProductVersion")) && gCProfile.systemVersion[0] != '\0') {
            replacement = gCProfile.systemVersion;
        } else if (CFEqual(property, CFSTR("BuildVersion")) && gCProfile.buildVersion[0] != '\0') {
            replacement = gCProfile.buildVersion;
        } else if ((CFEqual(property, CFSTR("DeviceName")) ||
                    CFEqual(property, CFSTR("UserAssignedDeviceName")) ||
                    CFEqual(property, CFSTR("MarketingProductName"))) &&
                   gCProfile.deviceName[0] != '\0') {
            replacement = gCProfile.deviceName;
        }
        if (replacement) {
            return CFStringCreateWithCString(kCFAllocatorDefault, replacement, kCFStringEncodingUTF8);
        }
    }
    return NULL;
}

typedef CFTypeRef (*MGCopyAnswer_t)(CFStringRef property);
static MGCopyAnswer_t orig_MGCopyAnswer = NULL;
static CFTypeRef hooked_MGCopyAnswer(CFStringRef property) {
    CFTypeRef spoofed = MKSpoofMGProperty(property);
    if (spoofed != NULL) return spoofed;
    return orig_MGCopyAnswer ? orig_MGCopyAnswer(property) : NULL;
}

typedef CFTypeRef (*MGCopyAnswer_internal_t)(CFStringRef property, int *outError);
static MGCopyAnswer_internal_t orig_MGCopyAnswer_internal = NULL;
static CFTypeRef hooked_MGCopyAnswer_internal(CFStringRef property, int *outError) {
    CFTypeRef spoofed = MKSpoofMGProperty(property);
    if (spoofed != NULL) {
        if (outError != NULL) *outError = 0;
        return spoofed;
    }
    return orig_MGCopyAnswer_internal ? orig_MGCopyAnswer_internal(property, outError) : NULL;
}

static CFLocaleRef (*orig_CFLocaleCopyCurrent)(void);
static CFLocaleRef hooked_CFLocaleCopyCurrent(void) {
    if (gFakeCFLocale != NULL) {
        return (CFLocaleRef)CFRetain(gFakeCFLocale);
    }
    return orig_CFLocaleCopyCurrent ? orig_CFLocaleCopyCurrent() : NULL;
}

// ---------------- Constructor ----------------

%ctor {
    @autoreleasepool {
        NSString *bundleID = [NSBundle mainBundle].bundleIdentifier;
        if (bundleID.length == 0) return;

        if ([bundleID isEqualToString:@"com.apple.springboard"] ||
            [bundleID isEqualToString:@"com.apple.Preferences"]) {
            return;
        }

        MKDeviceProfile *profile = [MKConfig activeProfileForBundleID:bundleID];
        if (!profile) {
            return;
        }

        // Snapshot real OS version and pre-instantiate all objects BEFORE installing hooks
        NSOperatingSystemVersion hostOSVersion = [NSProcessInfo processInfo].operatingSystemVersion;
        gHasFakeOSVersion = MKParseOSVersion(profile.systemVersion, &gFakeOSVersion);

        memset(&gCProfile, 0, sizeof(gCProfile));
        MKCopyNSStringToBuf(profile.machine, gCProfile.machine, sizeof(gCProfile.machine));
        MKCopyNSStringToBuf(profile.hwModel, gCProfile.hwModel, sizeof(gCProfile.hwModel));
        MKCopyNSStringToBuf(profile.buildVersion, gCProfile.buildVersion, sizeof(gCProfile.buildVersion));
        MKCopyNSStringToBuf(profile.systemVersion, gCProfile.systemVersion, sizeof(gCProfile.systemVersion));
        MKCopyNSStringToBuf(profile.deviceName, gCProfile.deviceName, sizeof(gCProfile.deviceName));
        if (profile.machine.length > 0) {
            MKCopyNSStringToBuf([profile.deviceModel isEqualToString:@"iPad"] ? @"iPadOS" : @"iPhone OS",
                                gCProfile.productName, sizeof(gCProfile.productName));
        }
        if (profile.memSizeGB > 0) {
            gCProfile.memBytes = (uint64_t)profile.memSizeGB * 1024ULL * 1024ULL * 1024ULL;
        }
        if (profile.cpuCores > 0) {
            gCProfile.cpuCores = (int32_t)profile.cpuCores;
        }
        gCProfile.spoofRuntimeOSVersion = gHasFakeOSVersion &&
            (MKCompareOSVersion(gFakeOSVersion, hostOSVersion) != NSOrderedDescending);

        if (profile.spoofIDFV && profile.customIDFV.length > 0) {
            gFakeIDFV = [[NSUUID alloc] initWithUUIDString:profile.customIDFV];
        }
        if (profile.spoofIDFA && profile.customIDFA.length > 0) {
            gFakeIDFA = [[NSUUID alloc] initWithUUIDString:profile.customIDFA];
        }

        if (profile.localeID.length > 0) {
            gFakeLocale = [NSLocale localeWithLocaleIdentifier:profile.localeID];
            if (gFakeLocale != nil) {
                gFakeCFLocale = (CFLocaleRef)CFBridgingRetain(gFakeLocale);
            }
            NSString *langTag = [profile.localeID stringByReplacingOccurrencesOfString:@"_" withString:@"-"];
            NSString *lowerTag = langTag.lowercaseString;
            if ([lowerTag isEqualToString:@"zh-cn"]) {
                langTag = @"zh-Hans-CN";
            } else if ([lowerTag isEqualToString:@"zh-tw"]) {
                langTag = @"zh-Hant-TW";
            } else if ([lowerTag isEqualToString:@"zh-hk"]) {
                langTag = @"zh-Hant-HK";
            }
            gFakePreferredLanguages = @[langTag];
        }
        if (profile.timeZoneID.length > 0) {
            gFakeTimeZone = [NSTimeZone timeZoneWithName:profile.timeZoneID];
        }

        // Ensure optional frameworks are loaded before %init when their hooks are needed
        if (gFakeIDFA != nil) {
            dlopen("/System/Library/Frameworks/AdSupport.framework/AdSupport", RTLD_LAZY);
        }
        if (profile.carrierName.length > 0 || profile.carrierMCC.length > 0 ||
            profile.carrierMNC.length > 0 || profile.carrierISO.length > 0) {
            dlopen("/System/Library/Frameworks/CoreTelephony.framework/CoreTelephony", RTLD_LAZY);
        }

        gProfile = profile;
        gCProfileReady = YES;
        %init(MKObjCHooks);

        if (MKIsSafeForInlineHook((void *)uname)) {
            MSHookFunction((void *)uname, (void *)hooked_uname, (void **)&orig_uname);
        }
        if (MKIsSafeForInlineHook((void *)sysctl)) {
            MSHookFunction((void *)sysctl, (void *)hooked_sysctl, (void **)&orig_sysctl);
        }
        if (MKIsSafeForInlineHook((void *)sysctlbyname)) {
            MSHookFunction((void *)sysctlbyname, (void *)hooked_sysctlbyname, (void **)&orig_sysctlbyname);
        }

        if (gFakeCFLocale != NULL && MKIsSafeForInlineHook((void *)CFLocaleCopyCurrent)) {
            MSHookFunction((void *)CFLocaleCopyCurrent, (void *)hooked_CFLocaleCopyCurrent, (void **)&orig_CFLocaleCopyCurrent);
        }

        void *mgHandle = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_LAZY);
        void *mgSym = mgHandle ? dlsym(mgHandle, "MGCopyAnswer") : dlsym(RTLD_DEFAULT, "MGCopyAnswer");
        if (mgSym) {
            void *mgInternalSym = MKResolveMGCopyAnswerInternal(mgSym);
            if (mgInternalSym && MKIsSafeForInlineHook(mgInternalSym)) {
                MSHookFunction(mgInternalSym, (void *)hooked_MGCopyAnswer_internal, (void **)&orig_MGCopyAnswer_internal);
            } else if (MKIsSafeForInlineHook(mgSym)) {
                MSHookFunction(mgSym, (void *)hooked_MGCopyAnswer, (void **)&orig_MGCopyAnswer);
            }
        }
    }
}
