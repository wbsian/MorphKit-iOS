// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import "MKAppData.h"
#include <dlfcn.h>

@protocol MKApplicationProxy <NSObject>
+ (instancetype)applicationProxyForIdentifier:(NSString *)identifier;
@property (nonatomic, readonly) NSString *applicationIdentifier;
@property (nonatomic, readonly) NSString *applicationType;
@property (nonatomic, readonly, getter=isInstalled) BOOL installed;
@property (nonatomic, readonly) NSURL *dataContainerURL;
@end

@protocol MKAppProcessLookup <NSObject>
- (pid_t)pidForApplication:(NSString *)bundleID;
@end

@protocol MKAppProcessController <NSObject>
+ (instancetype)sharedService;
- (void)terminateApplication:(NSString *)bundleID forReason:(long long)reason
                   andReport:(bool)report withDescription:(NSString *)description;
@end

@protocol MKAppWorkspace <NSObject>
+ (instancetype)defaultWorkspace;
- (bool)openApplicationWithBundleID:(NSString *)bundleID;
@end

static void MKSetAppDataError(NSError **error, NSString *message, NSError *underlyingError) {
    if (!error) return;
    NSMutableDictionary *info = [@{NSLocalizedDescriptionKey: message} mutableCopy];
    if (underlyingError) info[NSUnderlyingErrorKey] = underlyingError;
    *error = [NSError errorWithDomain:@"com.sian.morphkit.app-data" code:1 userInfo:info];
}

@implementation MKAppData

+ (id<MKAppProcessLookup>)processLookup {
    static id<MKAppProcessLookup> lookup;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY | RTLD_LOCAL);
        id candidate = [[NSClassFromString(@"BKSSystemService") alloc] init];
        if ([candidate respondsToSelector:@selector(pidForApplication:)]) lookup = candidate;
    });
    return lookup;
}

+ (BOOL)closeAppIfRunning:(NSString *)bundleID lookup:(id<MKAppProcessLookup>)lookup error:(NSError **)error {
    if (!lookup) {
        MKSetAppDataError(error, @"当前系统无法确认目标 App 的运行状态，尚未清除数据。", nil);
        return NO;
    }
    if ([lookup pidForApplication:bundleID] <= 0) return YES;

    static id<MKAppProcessController> service;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dlopen("/System/Library/PrivateFrameworks/FrontBoardServices.framework/FrontBoardServices", RTLD_LAZY | RTLD_LOCAL);
        Class<MKAppProcessController> serviceClass = (Class<MKAppProcessController>)NSClassFromString(@"FBSSystemService");
        if ([serviceClass respondsToSelector:@selector(sharedService)]) service = [serviceClass sharedService];
    });
    if ([service respondsToSelector:@selector(terminateApplication:forReason:andReport:withDescription:)]) {
        [service terminateApplication:bundleID forReason:0 andReport:false withDescription:@"MorphKit local data reset"];
        NSTimeInterval deadline = NSProcessInfo.processInfo.systemUptime + 3;
        while (NSProcessInfo.processInfo.systemUptime < deadline) {
            if ([lookup pidForApplication:bundleID] <= 0) return YES;
            [NSThread sleepForTimeInterval:0.1];
        }
    }
    MKSetAppDataError(error, @"应用仍在运行。请从多任务界面关闭它后重试。", nil);
    return NO;
}

+ (NSURL *)dataDirectoryForBundleID:(NSString *)bundleID error:(NSError **)error {
    Class<MKApplicationProxy> proxyClass = (Class<MKApplicationProxy>)NSClassFromString(@"LSApplicationProxy");
    id<MKApplicationProxy> proxy = nil;
    if (bundleID.length > 0 && [proxyClass respondsToSelector:@selector(applicationProxyForIdentifier:)]) {
        proxy = [proxyClass applicationProxyForIdentifier:bundleID];
    }
    if (![proxy respondsToSelector:@selector(applicationIdentifier)] ||
        ![proxy respondsToSelector:@selector(applicationType)] ||
        ![proxy respondsToSelector:@selector(isInstalled)] ||
        ![proxy respondsToSelector:@selector(dataContainerURL)] ||
        !proxy.isInstalled || ![proxy.applicationType isEqualToString:@"User"] ||
        ![proxy.applicationIdentifier isEqualToString:bundleID]) {
        MKSetAppDataError(error, @"找不到与该 Bundle ID 匹配的已安装用户应用。", nil);
        return nil;
    }

    NSURL *rawDirectory = proxy.dataContainerURL;
    NSURL *directory = rawDirectory.URLByResolvingSymlinksInPath.URLByStandardizingPath;
    NSURL *base = [NSURL fileURLWithPath:@"/var/mobile/Containers/Data/Application" isDirectory:YES];
    NSString *basePath = base.URLByResolvingSymlinksInPath.URLByStandardizingPath.path;
    NSNumber *isDirectory = nil;
    NSNumber *isLink = nil;
    if (!directory.isFileURL || ![[directory URLByDeletingLastPathComponent].path isEqualToString:basePath] ||
        ![directory.lastPathComponent isEqualToString:rawDirectory.lastPathComponent] ||
        ![[NSUUID alloc] initWithUUIDString:directory.lastPathComponent] ||
        ![rawDirectory getResourceValue:&isDirectory forKey:NSURLIsDirectoryKey error:NULL] || !isDirectory.boolValue ||
        ![rawDirectory getResourceValue:&isLink forKey:NSURLIsSymbolicLinkKey error:NULL] || isLink.boolValue) {
        MKSetAppDataError(error, @"无法确认该应用的独立数据目录。", nil);
        return nil;
    }
    return directory;
}

+ (NSArray<NSURL *> *)removableItemsInDirectory:(NSURL *)directory error:(NSError **)error {
    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSArray<NSURLResourceKey> *keys = @[NSURLIsDirectoryKey, NSURLIsSymbolicLinkKey];
    NSArray<NSURL *> *items = [fileManager contentsOfDirectoryAtURL:directory includingPropertiesForKeys:keys options:0 error:error];
    if (!items) return nil;

    // Keep the system's container record and the directories created for a newly installed app.
    NSSet<NSString *> *standardPaths = [NSSet setWithArray:@[@"Documents", @"Library", @"tmp", @"Library/Caches", @"Library/Preferences"]];
    NSMutableArray<NSURL *> *pending = [items mutableCopy];
    NSMutableArray<NSURL *> *toRemove = [NSMutableArray array];
    NSString *rootPrefix = [directory.path stringByAppendingString:@"/"];
    while (pending.count > 0) {
        NSURL *item = pending.lastObject;
        [pending removeLastObject];
        if (![item.path hasPrefix:rootPrefix]) {
            MKSetAppDataError(error, @"数据目录在重置期间发生了变化。", nil);
            return nil;
        }
        NSString *relative = [item.path substringFromIndex:rootPrefix.length];
        if ([relative isEqualToString:@".com.apple.mobile_container_manager.metadata.plist"]) continue;
        if (![standardPaths containsObject:relative]) {
            [toRemove addObject:item];
            continue;
        }

        NSNumber *isDirectory = nil;
        NSNumber *isLink = nil;
        if (![item getResourceValue:&isDirectory forKey:NSURLIsDirectoryKey error:error] ||
            ![item getResourceValue:&isLink forKey:NSURLIsSymbolicLinkKey error:error]) return nil;
        if (!isDirectory.boolValue || isLink.boolValue) {
            MKSetAppDataError(error, @"应用的标准数据目录结构异常，无法安全重置。", nil);
            return nil;
        }
        NSArray<NSURL *> *children = [fileManager contentsOfDirectoryAtURL:item includingPropertiesForKeys:keys options:0 error:error];
        if (!children) return nil;
        [pending addObjectsFromArray:children];
    }
    return toRemove;
}

+ (BOOL)resetForFirstLaunchForBundleID:(NSString *)bundleID error:(NSError **)error {
    @synchronized (self) {
        NSURL *directory = [self dataDirectoryForBundleID:bundleID error:error];
        if (!directory) return NO;
        id<MKAppProcessLookup> lookup = [self processLookup];
        if (![self closeAppIfRunning:bundleID lookup:lookup error:error]) return NO;

        NSArray<NSURL *> *toRemove = [self removableItemsInDirectory:directory error:error];
        if (!toRemove) return NO;
        NSFileManager *fileManager = [NSFileManager defaultManager];
        NSUInteger failureCount = 0;
        NSError *firstError = nil;
        if ([lookup pidForApplication:bundleID] > 0) {
            MKSetAppDataError(error, @"应用已重新启动。请从多任务界面关闭它后重试。", nil);
            return NO;
        }
        for (NSURL *item in toRemove) {
            NSError *removeError = nil;
            // NSFileManager removes symbolic links themselves. Verify their parent before removing anything.
            NSURL *parent = [item URLByDeletingLastPathComponent];
            if (![parent.URLByResolvingSymlinksInPath.URLByStandardizingPath.path isEqualToString:parent.path]) {
                MKSetAppDataError(&removeError, @"数据目录在清理期间发生了变化。", nil);
            } else if ([fileManager removeItemAtURL:item error:&removeError]) {
                continue;
            } else if ([removeError.domain isEqualToString:NSCocoaErrorDomain] && removeError.code == NSFileNoSuchFileError) {
                continue;
            }
            if (!firstError) firstError = removeError;
            failureCount++;
        }
        if (failureCount > 0) {
            NSString *message = [NSString stringWithFormat:@"有 %lu 项未能清理。%@", (unsigned long)failureCount,
                                 firstError.localizedDescription ?: @"请关闭目标应用后重试。"];
            MKSetAppDataError(error, message, firstError);
            return NO;
        }

        NSURL *currentDirectory = [self dataDirectoryForBundleID:bundleID error:error];
        if (!currentDirectory) return NO;
        if (![currentDirectory.path isEqualToString:directory.path]) {
            MKSetAppDataError(error, @"重置期间应用的数据目录已变更，请重试。", nil);
            return NO;
        }
        NSArray<NSURL *> *remaining = [self removableItemsInDirectory:currentDirectory error:error];
        if (!remaining) return NO;
        if (remaining.count > 0 || [lookup pidForApplication:bundleID] > 0) {
            MKSetAppDataError(error, @"重置后检测到应用仍在运行或数据已重新生成。请关闭应用后重试。", nil);
            return NO;
        }
        return YES;
    }
}

+ (BOOL)openAppForBundleID:(NSString *)bundleID {
    Class<MKAppWorkspace> workspaceClass = (Class<MKAppWorkspace>)NSClassFromString(@"LSApplicationWorkspace");
    if (![workspaceClass respondsToSelector:@selector(defaultWorkspace)]) return NO;
    id<MKAppWorkspace> workspace = [workspaceClass defaultWorkspace];
    return [workspace respondsToSelector:@selector(openApplicationWithBundleID:)] &&
        [workspace openApplicationWithBundleID:bundleID];
}

@end
