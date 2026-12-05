// SPDX-License-Identifier: GPL-3.0-or-later

#import <UIKit/UIKit.h>

@interface MKStatusController : UIViewController
@property (nonatomic, copy) void (^openApps)(void);
@property (nonatomic, copy) void (^openTemplates)(void);
@end
