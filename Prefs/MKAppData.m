// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import "MKAppData.h"

@protocol MKApplicationProxy <NSObject>
+ (instancetype)applicationProxyForIdentifier:(NSString *)identifier;
@property (nonatomic, readonly) NSString *applicationIdentifier;
@property (nonatomic, readonly) NSString *applicationType;
@property (nonatomic, readonly, getter=isInstalled) BOOL installed;
@property (nonatomic, readonly) NSURL *dataContainerURL;
@end

static void MKSetAppDataError(NSError **error, NSString *message, NSError *underlyingError) {
    if (!error) return;
    NSMutableDictionary *info = [@{NSLocalizedDescriptionKey: message} mutableCopy];
    if (underlyingError) info[NSUnderlyingErrorKey] = underlyingError;
    *error = [NSError errorWithDomain:@"com.sian.morphkit.app-data" code:1 userInfo:info];
}

@implementation MKAppData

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

+ (BOOL)clearLocalDataForBundleID:(NSString *)bundleID error:(NSError **)error {
    @synchronized (self) {
        NSURL *directory = [self dataDirectoryForBundleID:bundleID error:error];
        if (!directory) return NO;

        NSFileManager *fileManager = [NSFileManager defaultManager];
        NSArray<NSURLResourceKey> *keys = @[NSURLIsDirectoryKey, NSURLIsSymbolicLinkKey];
        NSArray<NSURL *> *items = [fileManager contentsOfDirectoryAtURL:directory includingPropertiesForKeys:keys options:0 error:error];
        if (!items) return NO;

        // Preserve the container's metadata and the standard directories iOS sets up for the app.
        NSSet<NSString *> *standardPaths = [NSSet setWithArray:@[@"Documents", @"Library", @"tmp", @"Library/Caches", @"Library/Preferences"]];
        NSMutableArray<NSURL *> *pending = [items mutableCopy];
        NSMutableArray<NSURL *> *toRemove = [NSMutableArray array];
        NSString *rootPrefix = [directory.path stringByAppendingString:@"/"];
        while (pending.count > 0) {
            NSURL *item = pending.lastObject;
            [pending removeLastObject];
            if (![item.path hasPrefix:rootPrefix]) {
                MKSetAppDataError(error, @"数据目录在清理期间发生了变化。", nil);
                return NO;
            }
            NSString *relative = [item.path substringFromIndex:rootPrefix.length];
            if ([relative isEqualToString:@".com.apple.mobile_container_manager.metadata.plist"]) continue;

            if ([standardPaths containsObject:relative]) {
                NSNumber *isDirectory = nil;
                NSNumber *isLink = nil;
                if (![item getResourceValue:&isDirectory forKey:NSURLIsDirectoryKey error:error] ||
                    ![item getResourceValue:&isLink forKey:NSURLIsSymbolicLinkKey error:error]) return NO;
                if (isDirectory.boolValue && !isLink.boolValue) {
                    NSArray<NSURL *> *children = [fileManager contentsOfDirectoryAtURL:item includingPropertiesForKeys:keys options:0 error:error];
                    if (!children) return NO;
                    [pending addObjectsFromArray:children];
                    continue;
                }
            }
            [toRemove addObject:item];
        }

        NSUInteger failureCount = 0;
        NSError *firstError = nil;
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
        if (failureCount == 0) return YES;
        NSString *message = [NSString stringWithFormat:@"有 %lu 项未能清理。%@", (unsigned long)failureCount,
                             firstError.localizedDescription ?: @"请关闭目标应用后重试。"];
        MKSetAppDataError(error, message, firstError);
        return NO;
    }
}

@end
