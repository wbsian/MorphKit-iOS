// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef BOOL (^MKTemplateSelectionHandler)(NSString *key, NSError **error);

@interface MKTemplateListController : UITableViewController
- (instancetype)initWithSelectedKey:(nullable NSString *)selectedKey
                        excludedKey:(nullable NSString *)excludedKey
                              title:(NSString *)title
                           onSelect:(MKTemplateSelectionHandler)onSelect;
- (instancetype)initForChoosingBaseWithSelectedKey:(nullable NSString *)selectedKey
                                          onSelect:(MKTemplateSelectionHandler)onSelect;
@end

NS_ASSUME_NONNULL_END
