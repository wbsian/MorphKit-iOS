// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface MKAppData : NSObject
+ (BOOL)clearLocalDataForBundleID:(NSString *)bundleID error:(NSError **)error;
@end

NS_ASSUME_NONNULL_END
