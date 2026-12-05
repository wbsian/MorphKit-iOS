// SPDX-License-Identifier: GPL-3.0-or-later

#import <UIKit/UIKit.h>

// The Android/WebUI MorphKit palette, with both appearances resolved by UIKit.
static inline UIColor *MKColor(NSUInteger light, NSUInteger dark) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        NSUInteger hex = traits.userInterfaceStyle == UIUserInterfaceStyleDark ? dark : light;
        return [UIColor colorWithRed:((hex >> 16) & 255) / 255.0
                              green:((hex >> 8) & 255) / 255.0
                               blue:(hex & 255) / 255.0 alpha:1];
    }];
}

static inline UIColor *MKSurfaceColor(void) { return MKColor(0xf7f9fc, 0x101318); }
static inline UIColor *MKCardColor(void) { return MKColor(0xffffff, 0x171c24); }
static inline UIColor *MKAccentColor(void) { return MKColor(0x2b5ea7, 0x9cc3ff); }
static inline UIColor *MKSecondaryTextColor(void) { return MKColor(0x546070, 0x9aa6b8); }

static inline void MKApplyTableAppearance(UITableView *table) {
    table.backgroundColor = MKSurfaceColor();
    table.tintColor = MKAccentColor();
    table.separatorColor = MKColor(0xd6dfe9, 0x2c3544);
}
