// SPDX-License-Identifier: GPL-3.0-or-later

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface MKManualConfigController : UIViewController
- (instancetype)initWithBundleID:(NSString *)bundleID configuration:(NSDictionary *)configuration;
- (instancetype)initForTemplate:(nullable NSDictionary *)template;
@end

NS_ASSUME_NONNULL_END
