// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import "MKConfig.h"
#import <rootless.h>

NSString * const kMorphKitPrefsDomain = @"com.sian.morphkit";
NSString * const kMorphKitPrefsPath = @"/var/mobile/Library/Preferences/com.sian.morphkit.plist";

@implementation MKDeviceProfile
@end

@implementation MKConfig

+ (NSString *)resolvedPrefsPath {
    return ROOT_PATH_NS(kMorphKitPrefsPath);
}

+ (NSArray<NSDictionary<NSString *, id> *> *)builtInTemplates {
    return @[
        @{@"key": @"iphone16pm", @"title": @"iPhone 16 Pro Max (iOS 18.2)", @"machine": @"iPhone17,2", @"hwModel": @"D94AP", @"deviceName": @"iPhone 16 Pro Max", @"systemVersion": @"18.2", @"buildVersion": @"22C152", @"memSizeGB": @8, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"iphone16pro", @"title": @"iPhone 16 Pro (iOS 18.2)", @"machine": @"iPhone17,1", @"hwModel": @"D93AP", @"deviceName": @"iPhone 16 Pro", @"systemVersion": @"18.2", @"buildVersion": @"22C152", @"memSizeGB": @8, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"iphone16", @"title": @"iPhone 16 (iOS 18.1)", @"machine": @"iPhone17,3", @"hwModel": @"D47AP", @"deviceName": @"iPhone 16", @"systemVersion": @"18.1", @"buildVersion": @"22B83", @"memSizeGB": @8, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"iphone15pm", @"title": @"iPhone 15 Pro Max (iOS 17.6.1)", @"machine": @"iPhone16,2", @"hwModel": @"D84AP", @"deviceName": @"iPhone 15 Pro Max", @"systemVersion": @"17.6.1", @"buildVersion": @"21G93", @"memSizeGB": @8, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"iphone15pro", @"title": @"iPhone 15 Pro (iOS 17.6.1)", @"machine": @"iPhone16,1", @"hwModel": @"D83AP", @"deviceName": @"iPhone 15 Pro", @"systemVersion": @"17.6.1", @"buildVersion": @"21G93", @"memSizeGB": @8, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"iphone14pro", @"title": @"iPhone 14 Pro (iOS 16.6.1)", @"machine": @"iPhone15,2", @"hwModel": @"D73AP", @"deviceName": @"iPhone 14 Pro", @"systemVersion": @"16.6.1", @"buildVersion": @"20G81", @"memSizeGB": @6, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"iphone13mini", @"title": @"iPhone 13 mini (iOS 16.5)", @"machine": @"iPhone14,4", @"hwModel": @"D16AP", @"deviceName": @"iPhone 13 mini", @"systemVersion": @"16.5", @"buildVersion": @"20F66", @"memSizeGB": @4, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"iphone12pro", @"title": @"iPhone 12 Pro (iOS 16.4.1)", @"machine": @"iPhone13,3", @"hwModel": @"D53pAP", @"deviceName": @"iPhone 12 Pro", @"systemVersion": @"16.4.1", @"buildVersion": @"20E252", @"memSizeGB": @6, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"iphone11", @"title": @"iPhone 11 (iOS 16.3.1)", @"machine": @"iPhone12,1", @"hwModel": @"N104AP", @"deviceName": @"iPhone 11", @"systemVersion": @"16.3.1", @"buildVersion": @"20D67", @"memSizeGB": @4, @"cpuCores": @6, @"builtin": @YES},
        @{@"key": @"ipadpro_m4", @"title": @"iPad Pro M4 13-inch (iPadOS 18.1)", @"machine": @"iPad16,6", @"hwModel": @"J720AP", @"deviceName": @"iPad Pro", @"systemVersion": @"18.1", @"buildVersion": @"22B83", @"memSizeGB": @16, @"cpuCores": @10, @"builtin": @YES}
    ];
}

+ (NSArray<NSDictionary<NSString *, NSString *> *> *)carrierPresets {
    return @[
        @{@"key": @"", @"title": @"跟随系统", @"name": @"", @"mcc": @"", @"mnc": @"", @"iso": @""},
        @{@"key": @"cmcc", @"title": @"中国移动 (460/00)", @"name": @"中国移动", @"mcc": @"460", @"mnc": @"00", @"iso": @"cn"},
        @{@"key": @"cucc", @"title": @"中国联通 (460/01)", @"name": @"中国联通", @"mcc": @"460", @"mnc": @"01", @"iso": @"cn"},
        @{@"key": @"ctcc", @"title": @"中国电信 (460/03)", @"name": @"中国电信", @"mcc": @"460", @"mnc": @"03", @"iso": @"cn"},
        @{@"key": @"att",  @"title": @"AT&T (310/410)",    @"name": @"AT&T",    @"mcc": @"310", @"mnc": @"410", @"iso": @"us"}
    ];
}

+ (NSMutableDictionary *)loadRawPreferences {
    NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:[self resolvedPrefsPath]];
    if (!dict) {
        return [@{
            @"enabled": @YES,
            @"defaultTemplate": @"iphone16pm",
            @"templates": @{},
            @"apps": @{}
        } mutableCopy];
    }
    return [dict mutableCopy];
}

+ (BOOL)saveRawPreferences:(NSDictionary *)prefs {
    NSString *path = [self resolvedPrefsPath];
    NSString *dir = [path stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    return [prefs writeToFile:path atomically:YES];
}

+ (void)resetAllPreferences {
    [[NSFileManager defaultManager] removeItemAtPath:[self resolvedPrefsPath] error:nil];
}

+ (nullable NSString *)exportFullBackupJSON {
    NSDictionary *prefs = [self loadRawPreferences];
    NSData *data = [NSJSONSerialization dataWithJSONObject:prefs options:NSJSONWritingPrettyPrinted error:nil];
    if (!data) return nil;
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

+ (BOOL)importFullBackupFromJSON:(NSString *)jsonString error:(NSError **)error {
    NSData *data = [jsonString dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) return NO;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (![obj isKindOfClass:[NSDictionary class]]) return NO;
    NSDictionary *incoming = (NSDictionary *)obj;
    if (!incoming[@"apps"] && !incoming[@"templates"]) return NO;
    return [self saveRawPreferences:incoming];
}

+ (NSArray<NSDictionary<NSString *, id> *> *)allTemplates {
    NSMutableArray *result = [[self builtInTemplates] mutableCopy];
    NSDictionary *prefs = [self loadRawPreferences];
    NSDictionary *custom = prefs[@"templates"];
    if ([custom isKindOfClass:[NSDictionary class]]) {
        NSArray<NSString *> *keys = [[custom allKeys] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
        for (NSString *key in keys) {
            NSDictionary *entry = custom[key];
            if (![entry isKindOfClass:[NSDictionary class]]) continue;
            NSMutableDictionary *copy = [entry mutableCopy];
            copy[@"key"] = key;
            if (!copy[@"title"]) copy[@"title"] = key;
            copy[@"builtin"] = @NO;
            [result addObject:copy];
        }
    }
    return result;
}

+ (nullable NSDictionary<NSString *, id> *)templateForKey:(NSString *)key {
    if (key.length == 0) return nil;
    for (NSDictionary *tpl in [self allTemplates]) {
        if ([tpl[@"key"] isEqualToString:key]) {
            return tpl;
        }
    }
    return nil;
}

+ (NSMutableDictionary *)appConfigForBundleID:(NSString *)bundleID {
    NSDictionary *prefs = [self loadRawPreferences];
    NSDictionary *apps = prefs[@"apps"];
    if ([apps isKindOfClass:[NSDictionary class]] && [apps[bundleID] isKindOfClass:[NSDictionary class]]) {
        return [apps[bundleID] mutableCopy];
    }
    return [@{
        @"enabled": @NO,
        @"template": prefs[@"defaultTemplate"] ?: @"iphone16pm",
        @"spoofIDFV": @NO,
        @"spoofIDFA": @NO
    } mutableCopy];
}

+ (void)saveAppConfig:(NSDictionary *)appCfg forBundleID:(NSString *)bundleID {
    if (bundleID.length == 0) return;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSMutableDictionary *apps = [prefs[@"apps"] isKindOfClass:[NSDictionary class]]
        ? [prefs[@"apps"] mutableCopy]
        : [NSMutableDictionary dictionary];
    apps[bundleID] = appCfg;
    prefs[@"apps"] = apps;
    [self saveRawPreferences:prefs];
}

+ (void)removeAppConfigForBundleID:(NSString *)bundleID {
    if (bundleID.length == 0) return;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    if (![prefs[@"apps"] isKindOfClass:[NSDictionary class]]) return;
    NSMutableDictionary *apps = [prefs[@"apps"] mutableCopy];
    [apps removeObjectForKey:bundleID];
    prefs[@"apps"] = apps;
    [self saveRawPreferences:prefs];
}

+ (NSUInteger)configuredAppCount {
    NSDictionary *prefs = [self loadRawPreferences];
    NSDictionary *apps = prefs[@"apps"];
    if (![apps isKindOfClass:[NSDictionary class]]) return 0;
    NSUInteger count = 0;
    for (NSString *bid in apps) {
        NSDictionary *cfg = apps[bid];
        if ([cfg isKindOfClass:[NSDictionary class]] && [cfg[@"enabled"] boolValue]) {
            count++;
        }
    }
    return count;
}

+ (BOOL)saveCustomTemplate:(NSDictionary *)tpl forKey:(NSString *)key {
    if (key.length == 0) return NO;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSMutableDictionary *custom = [prefs[@"templates"] isKindOfClass:[NSDictionary class]]
        ? [prefs[@"templates"] mutableCopy]
        : [NSMutableDictionary dictionary];
    custom[key] = tpl;
    prefs[@"templates"] = custom;
    return [self saveRawPreferences:prefs];
}

+ (void)deleteCustomTemplateForKey:(NSString *)key {
    if (key.length == 0) return;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    if (![prefs[@"templates"] isKindOfClass:[NSDictionary class]]) return;
    NSMutableDictionary *custom = [prefs[@"templates"] mutableCopy];
    [custom removeObjectForKey:key];
    prefs[@"templates"] = custom;
    [self saveRawPreferences:prefs];
}

+ (nullable NSString *)exportCustomTemplatesJSON {
    NSDictionary *prefs = [self loadRawPreferences];
    NSDictionary *custom = [prefs[@"templates"] isKindOfClass:[NSDictionary class]] ? prefs[@"templates"] : @{};
    NSData *data = [NSJSONSerialization dataWithJSONObject:custom options:NSJSONWritingPrettyPrinted error:nil];
    if (!data) return nil;
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

+ (NSInteger)importCustomTemplatesFromJSON:(NSString *)jsonString error:(NSError **)error {
    NSData *data = [jsonString dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) return -1;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (![obj isKindOfClass:[NSDictionary class]]) return -1;

    NSDictionary *incoming = (NSDictionary *)obj;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSMutableDictionary *custom = [prefs[@"templates"] isKindOfClass:[NSDictionary class]]
        ? [prefs[@"templates"] mutableCopy]
        : [NSMutableDictionary dictionary];

    NSInteger imported = 0;
    for (NSString *key in incoming) {
        id val = incoming[key];
        if ([key isKindOfClass:[NSString class]] && key.length > 0 && [val isKindOfClass:[NSDictionary class]]) {
            custom[key] = val;
            imported++;
        }
    }
    prefs[@"templates"] = custom;
    [self saveRawPreferences:prefs];
    return imported;
}

+ (NSString *)deterministicUUIDForBundleID:(NSString *)bundleID kind:(NSString *)kind salt:(NSString *)salt {
    NSString *seed = [NSString stringWithFormat:@"morphkit.%@.%@.%@", kind, bundleID, salt.length > 0 ? salt : @"v1"];
    NSUInteger h1 = seed.hash;
    NSUInteger h2 = [[seed stringByAppendingString:@"_s2"] hash];
    return [NSString stringWithFormat:@"%08X-%04X-4%03X-A%03X-%012lX",
            (uint32_t)(h1 & 0xFFFFFFFF),
            (uint16_t)((h1 >> 32) & 0xFFFF),
            (uint16_t)(h2 & 0x0FFF),
            (uint16_t)((h2 >> 12) & 0x0FFF),
            (unsigned long)((h1 ^ (h2 << 16)) & 0xFFFFFFFFFFFFULL)];
}

+ (NSString *)nonEmptyString:(id)primary fallback:(id)fallback {
    if ([primary isKindOfClass:[NSString class]] && [(NSString *)primary length] > 0) {
        return (NSString *)primary;
    }
    if ([fallback isKindOfClass:[NSString class]] && [(NSString *)fallback length] > 0) {
        return (NSString *)fallback;
    }
    return @"";
}

+ (nullable MKDeviceProfile *)activeProfileForBundleID:(NSString *)bundleID {
    if (bundleID.length == 0) return nil;

    NSDictionary *prefs = [self loadRawPreferences];
    if (![prefs[@"enabled"] boolValue]) return nil;

    NSDictionary *apps = prefs[@"apps"];
    if (![apps isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *appCfg = apps[bundleID];
    if (![appCfg isKindOfClass:[NSDictionary class]] || ![appCfg[@"enabled"] boolValue]) {
        return nil;
    }

    NSString *tplKey = [self nonEmptyString:appCfg[@"template"] fallback:prefs[@"defaultTemplate"]];
    NSDictionary *tpl = [self templateForKey:tplKey] ?: [self builtInTemplates].firstObject;

    MKDeviceProfile *profile = [[MKDeviceProfile alloc] init];
    profile.templateKey = tplKey.length > 0 ? tplKey : @"iphone16pm";
    profile.displayName = [self nonEmptyString:tpl[@"title"] fallback:profile.templateKey];
    profile.machine = [self nonEmptyString:appCfg[@"machine"] fallback:tpl[@"machine"]];
    profile.hwModel = [self nonEmptyString:appCfg[@"hwModel"] fallback:tpl[@"hwModel"]];
    profile.deviceModel = [profile.machine hasPrefix:@"iPad"] ? @"iPad" : @"iPhone";
    profile.deviceName = [self nonEmptyString:appCfg[@"deviceName"] fallback:tpl[@"deviceName"]];
    profile.systemVersion = [self nonEmptyString:appCfg[@"systemVersion"] fallback:tpl[@"systemVersion"]];
    profile.buildVersion = [self nonEmptyString:appCfg[@"buildVersion"] fallback:tpl[@"buildVersion"]];

    NSUInteger appMem = [appCfg[@"memSizeGB"] unsignedIntegerValue];
    NSUInteger tplMem = [tpl[@"memSizeGB"] unsignedIntegerValue];
    profile.memSizeGB = appMem > 0 ? appMem : tplMem;

    NSUInteger appCpu = [appCfg[@"cpuCores"] unsignedIntegerValue];
    NSUInteger tplCpu = [tpl[@"cpuCores"] unsignedIntegerValue];
    profile.cpuCores = appCpu > 0 ? appCpu : tplCpu;

    double appScale = [appCfg[@"screenScale"] doubleValue];
    double tplScale = [tpl[@"screenScale"] doubleValue];
    profile.screenScale = appScale > 0 ? appScale : tplScale;

    NSString *loc = [self nonEmptyString:appCfg[@"localeID"] fallback:tpl[@"localeID"]];
    profile.localeID = loc.length > 0 ? loc : nil;

    NSString *tz = [self nonEmptyString:appCfg[@"timeZoneID"] fallback:tpl[@"timeZoneID"]];
    profile.timeZoneID = tz.length > 0 ? tz : nil;

    NSString *carrierKey = [self nonEmptyString:appCfg[@"carrierKey"] fallback:tpl[@"carrierKey"]];
    if (carrierKey.length > 0) {
        for (NSDictionary *cp in [self carrierPresets]) {
            if ([cp[@"key"] isEqualToString:carrierKey]) {
                profile.carrierName = cp[@"name"];
                profile.carrierMCC = cp[@"mcc"];
                profile.carrierMNC = cp[@"mnc"];
                profile.carrierISO = cp[@"iso"];
                break;
            }
        }
    }

    profile.spoofIDFV = [appCfg[@"spoofIDFV"] boolValue];
    if (profile.spoofIDFV) {
        NSString *salt = [self nonEmptyString:appCfg[@"idfvSalt"] fallback:@"v1"];
        profile.customIDFV = [self deterministicUUIDForBundleID:bundleID kind:@"idfv" salt:salt];
    }

    profile.spoofIDFA = [appCfg[@"spoofIDFA"] boolValue];
    if (profile.spoofIDFA) {
        NSString *salt = [self nonEmptyString:appCfg[@"idfaSalt"] fallback:@"v1"];
        profile.customIDFA = [self deterministicUUIDForBundleID:bundleID kind:@"idfa" salt:salt];
    }

    return profile;
}

@end
