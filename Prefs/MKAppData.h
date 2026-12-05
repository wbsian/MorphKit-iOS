// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface MKAppData : NSObject
+ (BOOL)resetForFirstLaunchForBundleID:(NSString *)bundleID error:(NSError **)error;
+ (BOOL)openAppForBundleID:(NSString *)bundleID;
@end

NS_ASSUME_NONNULL_END
