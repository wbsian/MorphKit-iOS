// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import "MKConfig.h"
#import <CommonCrypto/CommonDigest.h>
#import <CoreFoundation/CoreFoundation.h>
#import <rootless.h>
#include <limits.h>
#include <math.h>

NSString * const kMorphKitPrefsDomain = @"com.sian.morphkit";
NSString * const kMorphKitPrefsPath = @"/var/mobile/Library/Preferences/com.sian.morphkit.plist";
static NSString * const MKDefaultTemplateKey = @"iphone16pm";

static void MKSetConfigError(NSError **error, NSString *message) {
    if (error) {
        *error = [NSError errorWithDomain:kMorphKitPrefsDomain
                                    code:1
                                userInfo:@{NSLocalizedDescriptionKey: message}];
    }
}

static NSNumber *MKBooleanValue(id value) {
    if ([value isKindOfClass:[NSNumber class]]) {
        double number = [value doubleValue];
        if (number == 0 || number == 1) return @([value boolValue]);
    } else if ([value isKindOfClass:[NSString class]]) {
        NSString *text = [value lowercaseString];
        if ([@[@"yes", @"true", @"1"] containsObject:text]) return @YES;
        if ([@[@"no", @"false", @"0"] containsObject:text]) return @NO;
    }
    return nil;
}

static NSArray<NSString *> *MKProfileKeys(void) {
    return @[@"machine", @"hwModel", @"systemVersion", @"buildVersion", @"deviceName", @"memSizeGB",
             @"cpuCores", @"screenScale", @"localeID", @"timeZoneID", @"carrierKey"];
}

static BOOL MKProfileValueOverridesTemplate(NSString *key, id value) {
    if (!value) return NO;
    if ([@[@"localeID", @"timeZoneID", @"carrierKey"] containsObject:key]) return YES;
    if ([value isKindOfClass:[NSNumber class]]) return [value doubleValue] > 0;
    return [value length] > 0;
}

static NSString *MKUniqueTemplateKey(NSString *key, NSDictionary *templates, NSDictionary *builtIn) {
    NSString *candidate = key;
    NSUInteger suffix = 2;
    while (templates[candidate] || builtIn[candidate]) {
        candidate = [NSString stringWithFormat:@"%@-%lu", key, (unsigned long)suffix++];
    }
    return candidate;
}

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

+ (nullable NSNumber *)validatedOverrideNumberForKey:(NSString *)key value:(id)value {
    NSString *text = nil;
    if ([value isKindOfClass:[NSString class]]) {
        text = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    } else if ([value isKindOfClass:[NSNumber class]] && CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID()) {
        text = [value stringValue];
    }
    if (text.length == 0) return nil;

    NSScanner *scanner = [NSScanner scannerWithString:text];
    scanner.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    scanner.charactersToBeSkipped = nil;
    if ([key isEqualToString:@"screenScale"]) {
        double scale = 0;
        if ([scanner scanDouble:&scale] && scanner.isAtEnd && isfinite(scale) && scale >= 0) return @(scale);
    } else {
        BOOL memory = [key isEqualToString:@"memSizeGB"];
        if (!memory && ![key isEqualToString:@"cpuCores"]) return nil;
        long long count = 0;
        unsigned long long limit = memory ? ULLONG_MAX / (1024ULL * 1024 * 1024) : INT_MAX;
        if ([scanner scanLongLong:&count] && scanner.isAtEnd && count >= 0 && (unsigned long long)count <= limit) return @(count);
    }
    return nil;
}

+ (NSDictionary *)normalizedEntry:(NSDictionary *)entry template:(BOOL)isTemplate strict:(BOOL)strict error:(NSError **)error {
    NSArray *numericKeys = @[@"memSizeGB", @"cpuCores", @"screenScale"];
    NSArray *booleanKeys = isTemplate ? @[] : @[@"enabled", @"spoofIDFV", @"spoofIDFA"];
    NSArray *keys = [MKProfileKeys() arrayByAddingObjectsFromArray:isTemplate
        ? @[@"title"] : @[@"template", @"enabled", @"spoofIDFV", @"spoofIDFA", @"idfvSalt", @"idfaSalt"]];
    NSMutableDictionary *normalized = [entry mutableCopy];
    for (NSString *key in keys) {
        id value = entry[key];
        if (!value) continue;
        id valid = nil;
        if ([numericKeys containsObject:key]) {
            valid = [self validatedOverrideNumberForKey:key value:value];
        } else if ([booleanKeys containsObject:key]) {
            valid = MKBooleanValue(value);
        } else if ([value isKindOfClass:[NSString class]]) {
            valid = value;
        }
        if (valid) {
            normalized[key] = valid;
        } else if (strict) {
            MKSetConfigError(error, [NSString stringWithFormat:@"字段 %@ 的类型或数值无效。", key]);
            return nil;
        } else {
            [normalized removeObjectForKey:key];
        }
    }
    if (isTemplate) {
        [normalized removeObjectForKey:@"key"];
        [normalized removeObjectForKey:@"builtin"];
    }
    for (id extraKey in [normalized allKeys]) {
        if (normalized[extraKey] == [NSNull null]) {
            [normalized removeObjectForKey:extraKey];
        }
    }
    return normalized;
}

+ (NSMutableDictionary *)normalizedEntries:(id)entries template:(BOOL)isTemplate strict:(BOOL)strict error:(NSError **)error {
    NSMutableDictionary *normalized = [NSMutableDictionary dictionary];
    if (!entries) return normalized;
    if (![entries isKindOfClass:[NSDictionary class]]) {
        if (!strict) return normalized;
        MKSetConfigError(error, isTemplate ? @"templates 必须是以模板 ID 为键的对象。" : @"apps 必须是以 Bundle ID 为键的对象。");
        return nil;
    }
    for (id key in entries) {
        id entry = entries[key];
        if (![key isKindOfClass:[NSString class]] || [key length] == 0 || ![entry isKindOfClass:[NSDictionary class]]) {
            if (!strict) continue;
            MKSetConfigError(error, [NSString stringWithFormat:@"配置 %@ 必须是对象且键不能为空。", key]);
            return nil;
        }
        NSDictionary *value = [self normalizedEntry:entry template:isTemplate strict:strict error:error];
        if (!value) return nil;
        normalized[key] = value;
    }
    return normalized;
}

+ (NSDictionary *)builtInTemplatesByKey {
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    for (NSDictionary *tpl in [self builtInTemplates]) result[tpl[@"key"]] = tpl;
    return result;
}

+ (NSMutableDictionary *)normalizedPreferences:(NSDictionary *)prefs strict:(BOOL)strict error:(NSError **)error {
    NSNumber *enabled = MKBooleanValue(prefs[@"enabled"]);
    id defaultTemplate = prefs[@"defaultTemplate"];
    if (strict && ((prefs[@"enabled"] && !enabled) ||
                   (defaultTemplate && ![defaultTemplate isKindOfClass:[NSString class]]))) {
        MKSetConfigError(error, @"总开关或默认模板字段无效。");
        return nil;
    }
    NSMutableDictionary *apps = [self normalizedEntries:prefs[@"apps"] template:NO strict:strict error:error];
    if (!apps) return nil;
    NSMutableDictionary *templates = [self normalizedEntries:prefs[@"templates"] template:YES strict:strict error:error];
    if (!templates) return nil;

    // Legacy collisions always resolved to the built-in template. Keep those bindings and recover the custom entry.
    if (templates.count > 0) {
        NSDictionary *builtIn = [self builtInTemplatesByKey];
        for (NSString *key in builtIn) {
            if (templates[key]) {
                NSString *newKey = MKUniqueTemplateKey(key, templates, builtIn);
                NSMutableDictionary *recovered = [templates[key] mutableCopy];
                if (![recovered[@"title"] length]) recovered[@"title"] = key;
                templates[newKey] = recovered;
                [templates removeObjectForKey:key];
            }
        }
    }

    NSMutableDictionary *normalized = [prefs mutableCopy];
    normalized[@"enabled"] = enabled ?: @YES;
    normalized[@"defaultTemplate"] = [defaultTemplate isKindOfClass:[NSString class]] && [defaultTemplate length]
        ? defaultTemplate : MKDefaultTemplateKey;
    normalized[@"apps"] = apps;
    normalized[@"templates"] = templates;
    for (id extraKey in [normalized allKeys]) {
        if (normalized[extraKey] == [NSNull null]) {
            [normalized removeObjectForKey:extraKey];
        }
    }
    return normalized;
}

+ (NSMutableDictionary *)loadRawPreferences {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:[self resolvedPrefsPath]] ?: @{};
    return [self normalizedPreferences:prefs strict:NO error:NULL];
}

+ (BOOL)saveRawPreferences:(NSDictionary *)prefs error:(NSError **)error {
    if (![NSPropertyListSerialization propertyList:prefs isValidForFormat:NSPropertyListBinaryFormat_v1_0]) {
        MKSetConfigError(error, @"配置包含无法保存的值。");
        return NO;
    }
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:prefs format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
    if (!data) return NO;
    NSString *path = [self resolvedPrefsPath];
    if (![[NSFileManager defaultManager] createDirectoryAtPath:[path stringByDeletingLastPathComponent]
                                   withIntermediateDirectories:YES attributes:nil error:error]) return NO;
    if (![data writeToFile:path options:NSDataWritingAtomic error:error]) return NO;
    [[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions: @0644} ofItemAtPath:path error:NULL];
    return YES;
}

+ (BOOL)setEnabled:(BOOL)enabled error:(NSError **)error {
    NSMutableDictionary *prefs = [self loadRawPreferences];
    prefs[@"enabled"] = @(enabled);
    return [self saveRawPreferences:prefs error:error];
}

+ (BOOL)resetAllPreferencesWithError:(NSError **)error {
    NSError *removeError = nil;
    if ([[NSFileManager defaultManager] removeItemAtPath:[self resolvedPrefsPath] error:&removeError]) return YES;
    if ([removeError.domain isEqualToString:NSCocoaErrorDomain] && removeError.code == NSFileNoSuchFileError) return YES;
    if (error) *error = removeError;
    return NO;
}

+ (NSString *)JSONFromDictionary:(NSDictionary *)value {
    if (![NSJSONSerialization isValidJSONObject:value]) return nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:value options:NSJSONWritingPrettyPrinted error:NULL];
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
}

+ (NSDictionary *)dictionaryFromJSON:(NSString *)text error:(NSError **)error {
    NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
    if (data.length > 0) {
        id object = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
        if ([object isKindOfClass:[NSDictionary class]]) return object;
        if (!object) return nil;
    }
    MKSetConfigError(error, @"剪贴板内容必须是一个 JSON 对象。");
    return nil;
}

+ (nullable NSString *)exportFullBackupJSON {
    return [self JSONFromDictionary:[self loadRawPreferences]];
}

+ (BOOL)importFullBackupFromJSON:(NSString *)jsonString error:(NSError **)error {
    NSDictionary *incoming = [self dictionaryFromJSON:jsonString error:error];
    if (!incoming) return NO;
    if (!incoming[@"apps"] && !incoming[@"templates"]) {
        MKSetConfigError(error, @"备份必须包含 apps 或 templates。");
        return NO;
    }
    NSDictionary *prefs = [self normalizedPreferences:incoming strict:YES error:error];
    return prefs && [self saveRawPreferences:prefs error:error];
}

+ (NSDictionary *)displayTemplate:(NSDictionary *)entry forKey:(NSString *)key {
    NSMutableDictionary *copy = [entry mutableCopy];
    copy[@"key"] = key;
    if (![copy[@"title"] length]) copy[@"title"] = key;
    copy[@"builtin"] = @NO;
    return copy;
}

+ (NSArray<NSDictionary<NSString *, id> *> *)allTemplates {
    NSMutableArray *result = [[self builtInTemplates] mutableCopy];
    NSDictionary *custom = [self loadRawPreferences][@"templates"];
    NSMutableArray<NSDictionary *> *customTemplates = [NSMutableArray array];
    for (NSString *key in custom) [customTemplates addObject:[self displayTemplate:custom[key] forKey:key]];
    [customTemplates sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
        NSComparisonResult titleOrder = [left[@"title"] localizedCaseInsensitiveCompare:right[@"title"]];
        return titleOrder == NSOrderedSame ? [left[@"key"] compare:right[@"key"]] : titleOrder;
    }];
    [result addObjectsFromArray:customTemplates];
    return result;
}

+ (NSDictionary<NSString *, NSDictionary *> *)templatesByKeyForPreferences:(NSDictionary *)prefs {
    NSMutableDictionary *result = [[self builtInTemplatesByKey] mutableCopy];
    NSDictionary *custom = prefs[@"templates"];
    for (NSString *key in custom) result[key] = [self displayTemplate:custom[key] forKey:key];
    return result;
}

+ (NSDictionary<NSString *, id> *)templateForAppConfig:(NSDictionary *)appCfg preferences:(NSDictionary *)prefs templatesByKey:(NSDictionary *)templatesByKey {
    NSString *key = appCfg[@"template"];
    if (key.length == 0) key = prefs[@"defaultTemplate"];
    return templatesByKey[key ?: MKDefaultTemplateKey] ?: templatesByKey[MKDefaultTemplateKey];
}

+ (NSMutableDictionary *)appConfigForBundleID:(NSString *)bundleID {
    NSDictionary *prefs = [self loadRawPreferences];
    NSDictionary *apps = prefs[@"apps"];
    return [apps[bundleID] mutableCopy] ?: [@{@"enabled": @NO, @"spoofIDFV": @NO, @"spoofIDFA": @NO} mutableCopy];
}

+ (BOOL)saveAppConfig:(NSDictionary *)appCfg forBundleID:(NSString *)bundleID error:(NSError **)error {
    NSDictionary *validated = [self normalizedEntry:appCfg template:NO strict:YES error:error];
    if (!validated) return NO;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSMutableDictionary *apps = prefs[@"apps"];
    apps[bundleID] = validated;
    return [self saveRawPreferences:prefs error:error];
}

+ (BOOL)removeAppConfigForBundleID:(NSString *)bundleID error:(NSError **)error {
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSMutableDictionary *apps = prefs[@"apps"];
    if (!apps[bundleID]) return YES;
    [apps removeObjectForKey:bundleID];
    return [self saveRawPreferences:prefs error:error];
}

+ (BOOL)saveCustomTemplate:(NSDictionary *)tpl forKey:(NSString *)key error:(NSError **)error {
    NSDictionary *validated = [self normalizedEntry:tpl template:YES strict:YES error:error];
    if (!validated) return NO;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSMutableDictionary *custom = prefs[@"templates"];
    if (key && !custom[key]) {
        MKSetConfigError(error, @"此自定义模板已不存在。");
        return NO;
    }
    if (!key) key = MKUniqueTemplateKey([NSUUID UUID].UUIDString, custom, [self builtInTemplatesByKey]);
    custom[key] = validated;
    return [self saveRawPreferences:prefs error:error];
}

+ (BOOL)saveAppConfig:(NSDictionary *)appCfg forBundleID:(NSString *)bundleID asTemplateNamed:(NSString *)name error:(NSError **)error {
    NSDictionary *validatedApp = [self normalizedEntry:appCfg template:NO strict:YES error:error];
    if (!validatedApp) return NO;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSDictionary *templates = [self templatesByKeyForPreferences:prefs];
    NSDictionary *base = [self templateForAppConfig:validatedApp preferences:prefs templatesByKey:templates];
    NSMutableDictionary *tpl = [base mutableCopy];
    tpl[@"title"] = name;
    for (NSString *key in MKProfileKeys()) {
        id value = validatedApp[key];
        if (MKProfileValueOverridesTemplate(key, value)) tpl[key] = value;
    }
    NSDictionary *validated = [self normalizedEntry:tpl template:YES strict:YES error:error];
    if (!validated) return NO;
    NSMutableDictionary *custom = prefs[@"templates"];
    NSMutableDictionary *apps = prefs[@"apps"];
    NSString *key = MKUniqueTemplateKey([NSUUID UUID].UUIDString, custom, [self builtInTemplatesByKey]);
    custom[key] = validated;
    NSMutableDictionary *updated = [validatedApp mutableCopy];
    [updated removeObjectsForKeys:MKProfileKeys()];
    updated[@"template"] = key;
    apps[bundleID] = updated;
    return [self saveRawPreferences:prefs error:error];
}

+ (NSArray<NSString *> *)bundleIDsUsingTemplate:(NSString *)key preferences:(NSDictionary *)prefs {
    NSDictionary *apps = prefs[@"apps"];
    NSMutableArray<NSString *> *result = [NSMutableArray array];
    for (NSString *bundleID in apps) {
        NSString *bound = apps[bundleID][@"template"];
        if (bound.length == 0) bound = prefs[@"defaultTemplate"];
        if ([key isEqualToString:bound]) [result addObject:bundleID];
    }
    return [result sortedArrayUsingSelector:@selector(compare:)];
}

+ (BOOL)deleteCustomTemplateForKey:(NSString *)key replacement:(nullable NSString *)replacement error:(NSError **)error {
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSMutableDictionary *custom = prefs[@"templates"];
    if (!custom[key]) return YES;
    NSArray *bundleIDs = [self bundleIDsUsingTemplate:key preferences:prefs];
    BOOL isDefault = [prefs[@"defaultTemplate"] isEqualToString:key];
    if (isDefault || bundleIDs.count > 0) {
        NSDictionary *templates = [self templatesByKeyForPreferences:prefs];
        if (replacement.length == 0 || [replacement isEqualToString:key] || !templates[replacement]) {
            MKSetConfigError(error, @"此模板仍在使用，请选择替换模板后再删除。");
            return NO;
        }
        if (isDefault) prefs[@"defaultTemplate"] = replacement;
        NSMutableDictionary *apps = prefs[@"apps"];
        for (NSString *bundleID in bundleIDs) {
            NSMutableDictionary *app = [apps[bundleID] mutableCopy];
            if ([app[@"template"] length] > 0) {
                app[@"template"] = replacement;
                apps[bundleID] = app;
            }
        }
    }
    [custom removeObjectForKey:key];
    return [self saveRawPreferences:prefs error:error];
}

+ (nullable NSString *)exportCustomTemplatesJSON {
    return [self JSONFromDictionary:[self loadRawPreferences][@"templates"]];
}

+ (NSInteger)importCustomTemplatesFromJSON:(NSString *)jsonString error:(NSError **)error {
    NSDictionary *object = [self dictionaryFromJSON:jsonString error:error];
    if (!object) return -1;
    NSDictionary *incoming = [self normalizedEntries:object template:YES strict:YES error:error];
    if (!incoming) return -1;
    NSMutableDictionary *prefs = [self loadRawPreferences];
    NSMutableDictionary *custom = prefs[@"templates"];
    NSDictionary *builtIn = [self builtInTemplatesByKey];
    NSInteger imported = 0;
    for (NSString *key in [[incoming allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
        NSDictionary *entry = incoming[key];
        NSString *destination = key;
        NSUInteger suffix = 2;
        while (builtIn[destination] || (custom[destination] && ![custom[destination] isEqual:entry])) {
            if (![entry[@"title"] length]) {
                NSMutableDictionary *named = [entry mutableCopy];
                named[@"title"] = key;
                entry = named;
            }
            do {
                destination = [NSString stringWithFormat:@"%@-%lu", key, (unsigned long)suffix++];
            } while (incoming[destination]);
        }
        if (custom[destination]) continue;
        custom[destination] = entry;
        imported++;
    }
    if (imported > 0 && ![self saveRawPreferences:prefs error:error]) return -1;
    return imported;
}

+ (NSString *)deterministicUUIDForBundleID:(NSString *)bundleID kind:(NSString *)kind salt:(NSString *)salt {
    NSString *seed = [NSString stringWithFormat:@"morphkit.%@.%@.%@", kind, bundleID, salt.length > 0 ? salt : @"v1"];
    NSData *seedData = [seed dataUsingEncoding:NSUTF8StringEncoding];
    uint8_t digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(seedData.bytes, (CC_LONG)seedData.length, digest);
    // RFC 4122 UUIDv4 version & variant bits
    digest[6] = (digest[6] & 0x0F) | 0x40;
    digest[8] = (digest[8] & 0x3F) | 0x80;
    return [NSString stringWithFormat:
            @"%02X%02X%02X%02X-%02X%02X-%02X%02X-%02X%02X-%02X%02X%02X%02X%02X%02X",
            digest[0], digest[1], digest[2], digest[3],
            digest[4], digest[5], digest[6], digest[7],
            digest[8], digest[9], digest[10], digest[11],
            digest[12], digest[13], digest[14], digest[15]];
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

    NSDictionary *tpl = [self templateForAppConfig:appCfg preferences:prefs templatesByKey:[self templatesByKeyForPreferences:prefs]];

    MKDeviceProfile *profile = [[MKDeviceProfile alloc] init];
    profile.templateKey = tpl[@"key"];
    profile.displayName = [self nonEmptyString:tpl[@"title"] fallback:profile.templateKey];
    profile.machine = [self nonEmptyString:appCfg[@"machine"] fallback:tpl[@"machine"]];
    profile.hwModel = [self nonEmptyString:appCfg[@"hwModel"] fallback:tpl[@"hwModel"]];
    profile.deviceModel = profile.machine.length > 0 ? ([profile.machine hasPrefix:@"iPad"] ? @"iPad" : @"iPhone") : @"";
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

    // An absent override inherits the template. An explicit empty value follows the system.
    NSString *loc = appCfg[@"localeID"] ?: tpl[@"localeID"];
    profile.localeID = loc.length > 0 ? loc : nil;

    NSString *tz = appCfg[@"timeZoneID"] ?: tpl[@"timeZoneID"];
    profile.timeZoneID = tz.length > 0 ? tz : nil;

    NSString *carrierKey = appCfg[@"carrierKey"] ?: tpl[@"carrierKey"];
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
