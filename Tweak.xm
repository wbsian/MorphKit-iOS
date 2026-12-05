// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <sys/utsname.h>
#import <sys/sysctl.h>
#import <dlfcn.h>
#import <string.h>
#import <errno.h>
#import <substrate.h>
#import "MKConfig.h"

static MKDeviceProfile *gProfile = nil;
static NSLocale *gFakeLocale = nil;
static NSArray<NSString *> *gFakePreferredLanguages = nil;
static NSTimeZone *gFakeTimeZone = nil;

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
    if (gProfile.spoofIDFV && gProfile.customIDFV.length > 0) {
        NSUUID *fakeUUID = [[NSUUID alloc] initWithUUIDString:gProfile.customIDFV];
        if (fakeUUID) return fakeUUID;
    }
    return %orig;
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
    if (gProfile.systemVersion.length > 0) {
        NSArray<NSString *> *parts = [gProfile.systemVersion componentsSeparatedByString:@"."];
        NSOperatingSystemVersion ver = {0, 0, 0};
        if (parts.count > 0) ver.majorVersion = [parts[0] integerValue];
        if (parts.count > 1) ver.minorVersion = [parts[1] integerValue];
        if (parts.count > 2) ver.patchVersion = [parts[2] integerValue];
        return ver;
    }
    return %orig;
}

- (unsigned long long)physicalMemory {
    if (gProfile.memSizeGB > 0) {
        return (unsigned long long)gProfile.memSizeGB * 1024ULL * 1024ULL * 1024ULL;
    }
    return %orig;
}

- (NSUInteger)processorCount {
    return gProfile.cpuCores > 0 ? gProfile.cpuCores : %orig;
}

- (NSUInteger)activeProcessorCount {
    return gProfile.cpuCores > 0 ? gProfile.cpuCores : %orig;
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

%end

%hook ASIdentifierManager

- (NSUUID *)advertisingIdentifier {
    if (gProfile.spoofIDFA && gProfile.customIDFA.length > 0) {
        NSUUID *fakeUUID = [[NSUUID alloc] initWithUUIDString:gProfile.customIDFA];
        if (fakeUUID) return fakeUUID;
    }
    return %orig;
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

// ---------------- C-Level Helpers & Hooks ----------------

static int writeSysctlString(NSString *value, void *oldp, size_t *oldlenp) {
    const char *cstr = value.UTF8String;
    if (!cstr) return -1;
    size_t needed = strlen(cstr) + 1;
    if (oldp == NULL) {
        if (oldlenp) *oldlenp = needed;
        return 0;
    }
    if (oldlenp) {
        if (*oldlenp < needed) {
            *oldlenp = needed;
            errno = ENOMEM;
            return -1;
        }
        memcpy(oldp, cstr, needed);
        *oldlenp = needed;
        return 0;
    }
    return -1;
}

static int writeSysctlU64(uint64_t val, void *oldp, size_t *oldlenp) {
    if (oldp == NULL) {
        if (oldlenp) *oldlenp = sizeof(uint64_t);
        return 0;
    }
    if (oldlenp && *oldlenp >= sizeof(uint64_t)) {
        memcpy(oldp, &val, sizeof(uint64_t));
        *oldlenp = sizeof(uint64_t);
        return 0;
    }
    return -1;
}

static int writeSysctlI32(int32_t val, void *oldp, size_t *oldlenp) {
    if (oldp == NULL) {
        if (oldlenp) *oldlenp = sizeof(int32_t);
        return 0;
    }
    if (oldlenp && *oldlenp >= sizeof(int32_t)) {
        memcpy(oldp, &val, sizeof(int32_t));
        *oldlenp = sizeof(int32_t);
        return 0;
    }
    return -1;
}

static int (*orig_uname)(struct utsname *);
static int hooked_uname(struct utsname *buf) {
    int ret = orig_uname(buf);
    if (ret == 0 && buf != NULL && gProfile.machine.length > 0) {
        const char *m = gProfile.machine.UTF8String;
        if (m) {
            strlcpy(buf->machine, m, sizeof(buf->machine));
        }
    }
    return ret;
}

static int (*orig_sysctl)(int *, u_int, void *, size_t *, void *, size_t);
static int hooked_sysctl(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name != NULL && namelen >= 2 && gProfile != nil && newp == NULL) {
        if (name[0] == CTL_HW) {
            if (name[1] == HW_MACHINE && gProfile.machine.length > 0) {
                int r = writeSysctlString(gProfile.machine, oldp, oldlenp);
                if (r == 0 || errno == ENOMEM) return r;
            } else if (name[1] == HW_MODEL && gProfile.hwModel.length > 0) {
                int r = writeSysctlString(gProfile.hwModel, oldp, oldlenp);
                if (r == 0 || errno == ENOMEM) return r;
            } else if (name[1] == HW_MEMSIZE && gProfile.memSizeGB > 0) {
                uint64_t memBytes = (uint64_t)gProfile.memSizeGB * 1024ULL * 1024ULL * 1024ULL;
                if (writeSysctlU64(memBytes, oldp, oldlenp) == 0) return 0;
            } else if (name[1] == HW_NCPU && gProfile.cpuCores > 0) {
                if (writeSysctlI32((int32_t)gProfile.cpuCores, oldp, oldlenp) == 0) return 0;
            }
        } else if (name[0] == CTL_KERN) {
            if (name[1] == KERN_OSVERSION && gProfile.buildVersion.length > 0) {
                int r = writeSysctlString(gProfile.buildVersion, oldp, oldlenp);
                if (r == 0 || errno == ENOMEM) return r;
            }
        }
    }
    return orig_sysctl(name, namelen, oldp, oldlenp, newp, newlen);
}

static int (*orig_sysctlbyname)(const char *, void *, size_t *, void *, size_t);
static int hooked_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name != NULL && gProfile != nil && newp == NULL) {
        if (strcmp(name, "hw.memsize") == 0 && gProfile.memSizeGB > 0) {
            uint64_t memBytes = (uint64_t)gProfile.memSizeGB * 1024ULL * 1024ULL * 1024ULL;
            if (writeSysctlU64(memBytes, oldp, oldlenp) == 0) return 0;
        }
        if ((strcmp(name, "hw.ncpu") == 0 ||
             strcmp(name, "hw.physicalcpu") == 0 ||
             strcmp(name, "hw.logicalcpu") == 0) &&
            gProfile.cpuCores > 0) {
            if (writeSysctlI32((int32_t)gProfile.cpuCores, oldp, oldlenp) == 0) return 0;
        }

        NSString *replacement = nil;
        if (strcmp(name, "hw.machine") == 0) {
            replacement = gProfile.machine;
        } else if (strcmp(name, "hw.model") == 0 || strcmp(name, "hw.targettype") == 0) {
            replacement = gProfile.hwModel;
        } else if (strcmp(name, "kern.osversion") == 0) {
            replacement = gProfile.buildVersion;
        } else if (strcmp(name, "kern.osproductversion") == 0) {
            replacement = gProfile.systemVersion;
        }

        if (replacement.length > 0) {
            int r = writeSysctlString(replacement, oldp, oldlenp);
            if (r == 0 || errno == ENOMEM) return r;
        }
    }
    return orig_sysctlbyname(name, oldp, oldlenp, newp, newlen);
}

typedef CFTypeRef (*MGCopyAnswer_t)(CFStringRef property);
static MGCopyAnswer_t orig_MGCopyAnswer = NULL;
static CFTypeRef hooked_MGCopyAnswer(CFStringRef property) {
    if (property != NULL && gProfile != nil) {
        NSString *key = (__bridge NSString *)property;
        if ([key isEqualToString:@"ProductType"] && gProfile.machine.length > 0) {
            return CFBridgingRetain([gProfile.machine copy]);
        }
        if ([key isEqualToString:@"HardwareModel"] && gProfile.hwModel.length > 0) {
            return CFBridgingRetain([gProfile.hwModel copy]);
        }
        if ([key isEqualToString:@"ProductName"]) {
            return CFBridgingRetain([gProfile.deviceModel isEqualToString:@"iPad"] ? @"iPadOS" : @"iPhone OS");
        }
        if ([key isEqualToString:@"ProductVersion"] && gProfile.systemVersion.length > 0) {
            return CFBridgingRetain([gProfile.systemVersion copy]);
        }
        if ([key isEqualToString:@"BuildVersion"] && gProfile.buildVersion.length > 0) {
            return CFBridgingRetain([gProfile.buildVersion copy]);
        }
        if (([key isEqualToString:@"DeviceName"] ||
             [key isEqualToString:@"UserAssignedDeviceName"] ||
             [key isEqualToString:@"MarketingProductName"]) &&
            gProfile.deviceName.length > 0) {
            return CFBridgingRetain([gProfile.deviceName copy]);
        }
    }
    return orig_MGCopyAnswer(property);
}

static CFLocaleRef (*orig_CFLocaleCopyCurrent)(void);
static CFLocaleRef hooked_CFLocaleCopyCurrent(void) {
    if (gFakeLocale != nil) {
        return (CFLocaleRef)CFBridgingRetain(gFakeLocale);
    }
    return orig_CFLocaleCopyCurrent();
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

        // Pre-instantiate locale/preferredLanguages/timezone BEFORE hooks to avoid recursion
        if (profile.localeID.length > 0) {
            gFakeLocale = [NSLocale localeWithLocaleIdentifier:profile.localeID];
            NSString *langTag = [profile.localeID stringByReplacingOccurrencesOfString:@"_" withString:@"-"];
            if ([langTag.lowercaseString isEqualToString:@"zh-cn"]) {
                langTag = @"zh-Hans-CN";
            } else if ([langTag.lowercaseString isEqualToString:@"zh-tw"]) {
                langTag = @"zh-Hant-TW";
            }
            gFakePreferredLanguages = @[langTag];
        }
        if (profile.timeZoneID.length > 0) {
            gFakeTimeZone = [NSTimeZone timeZoneWithName:profile.timeZoneID];
        }

        gProfile = profile;
        %init(MKObjCHooks);

        MSHookFunction((void *)uname, (void *)hooked_uname, (void **)&orig_uname);
        MSHookFunction((void *)sysctl, (void *)hooked_sysctl, (void **)&orig_sysctl);
        MSHookFunction((void *)sysctlbyname, (void *)hooked_sysctlbyname, (void **)&orig_sysctlbyname);

        if (gFakeLocale != nil) {
            MSHookFunction((void *)CFLocaleCopyCurrent, (void *)hooked_CFLocaleCopyCurrent, (void **)&orig_CFLocaleCopyCurrent);
        }

        void *mgSym = dlsym(RTLD_DEFAULT, "MGCopyAnswer");
        if (mgSym) {
            MSHookFunction(mgSym, (void *)hooked_MGCopyAnswer, (void **)&orig_MGCopyAnswer);
        }
    }
}
