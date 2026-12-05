// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString * const kMorphKitPrefsPath;
extern NSString * const kMorphKitPrefsDomain;

@interface MKDeviceProfile : NSObject
@property (nonatomic, copy) NSString *templateKey;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *machine;       // e.g. iPhone17,2
@property (nonatomic, copy) NSString *hwModel;       // e.g. D94AP
@property (nonatomic, copy) NSString *deviceModel;   // e.g. iPhone / iPad
@property (nonatomic, copy) NSString *deviceName;    // e.g. iPhone 16 Pro Max
@property (nonatomic, copy) NSString *systemVersion; // e.g. 18.2
@property (nonatomic, copy) NSString *buildVersion;  // e.g. 22C152
@property (nonatomic, assign) NSUInteger memSizeGB;  // 0 = unchanged
@property (nonatomic, assign) NSUInteger cpuCores;   // 0 = unchanged
@property (nonatomic, assign) double screenScale;    // 0 = unchanged
@property (nonatomic, copy, nullable) NSString *localeID;
@property (nonatomic, copy, nullable) NSString *timeZoneID;
@property (nonatomic, copy, nullable) NSString *carrierName;
@property (nonatomic, copy, nullable) NSString *carrierMCC;
@property (nonatomic, copy, nullable) NSString *carrierMNC;
@property (nonatomic, copy, nullable) NSString *carrierISO;
@property (nonatomic, assign) BOOL spoofIDFV;
@property (nonatomic, copy, nullable) NSString *customIDFV;
@property (nonatomic, assign) BOOL spoofIDFA;
@property (nonatomic, copy, nullable) NSString *customIDFA;
@end

@interface MKConfig : NSObject
+ (NSArray<NSDictionary<NSString *, id> *> *)builtInTemplates;
+ (NSArray<NSDictionary<NSString *, id> *> *)allTemplates;
+ (NSDictionary<NSString *, NSDictionary *> *)templatesByKeyForPreferences:(NSDictionary *)prefs;
+ (NSDictionary<NSString *, id> *)templateForAppConfig:(NSDictionary *)appCfg
                                          preferences:(NSDictionary *)prefs
                                       templatesByKey:(NSDictionary *)templatesByKey;
+ (NSArray<NSDictionary<NSString *, NSString *> *> *)carrierPresets;
+ (nullable NSNumber *)validatedOverrideNumberForKey:(NSString *)key value:(id)value;

+ (NSMutableDictionary *)loadRawPreferences;
+ (BOOL)setEnabled:(BOOL)enabled error:(NSError **)error;
+ (BOOL)resetAllPreferencesWithError:(NSError **)error;

+ (nullable NSString *)exportFullBackupJSON;
+ (BOOL)importFullBackupFromJSON:(NSString *)jsonString error:(NSError **)error;

+ (NSMutableDictionary *)appConfigForBundleID:(NSString *)bundleID;
+ (BOOL)saveAppConfig:(NSDictionary *)appCfg forBundleID:(NSString *)bundleID error:(NSError **)error;
+ (BOOL)removeAppConfigForBundleID:(NSString *)bundleID error:(NSError **)error;

+ (BOOL)saveCustomTemplate:(NSDictionary *)tpl forKey:(nullable NSString *)key error:(NSError **)error;
+ (BOOL)saveAppConfig:(NSDictionary *)appCfg
          forBundleID:(NSString *)bundleID
    asTemplateNamed:(NSString *)name
                error:(NSError **)error;
+ (NSArray<NSString *> *)bundleIDsUsingTemplate:(NSString *)key preferences:(NSDictionary *)prefs;
+ (BOOL)deleteCustomTemplateForKey:(NSString *)key replacement:(nullable NSString *)replacement error:(NSError **)error;
+ (nullable NSString *)exportCustomTemplatesJSON;
+ (NSInteger)importCustomTemplatesFromJSON:(NSString *)jsonString error:(NSError **)error;

+ (nullable MKDeviceProfile *)activeProfileForBundleID:(NSString *)bundleID;
@end

NS_ASSUME_NONNULL_END
