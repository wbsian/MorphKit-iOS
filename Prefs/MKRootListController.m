// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import "MKAppearance.h"
#import "MKAppListController.h"
#import "MKConfig.h"
#import "MKStatusController.h"
#import "MKTemplateListController.h"

@interface MKSettingsListController : PSListController
@end

typedef NS_ENUM(NSInteger, MKTab) {
    MKTabStatus,
    MKTabApps,
    MKTabTemplates,
    MKTabSettings,
};

@interface MKRootListController : PSViewController <UITabBarDelegate>
@property (nonatomic, strong) UIView *pageHost;
@property (nonatomic, strong) UITabBar *tabBar;
@property (nonatomic, copy) NSArray<UIViewController *> *pages;
@property (nonatomic, weak) UIViewController *currentPage;
@property (nonatomic, assign) BOOL onScreen;
@end

@implementation MKRootListController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"MorphKit";
    self.view.backgroundColor = MKSurfaceColor();
    self.definesPresentationContext = YES;

    MKStatusController *status = [MKStatusController new];
    __weak typeof(self) weakSelf = self;
    status.openApps = ^{ [weakSelf selectTab:MKTabApps]; };
    status.openTemplates = ^{ [weakSelf selectTab:MKTabTemplates]; };
    self.pages = @[status, [MKAppListController new], [MKTemplateListController new], [MKSettingsListController new]];

    self.pageHost = [UIView new];
    self.pageHost.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.pageHost];

    UITabBar *bar = [UITabBar new];
    bar.delegate = self;
    bar.tintColor = MKAccentColor();
    bar.unselectedItemTintColor = MKSecondaryTextColor();
    bar.items = @[
        [[UITabBarItem alloc] initWithTitle:@"状态" image:[UIImage systemImageNamed:@"chart.bar.xaxis"] tag:MKTabStatus],
        [[UITabBarItem alloc] initWithTitle:@"应用" image:[UIImage systemImageNamed:@"square.grid.2x2.fill"] tag:MKTabApps],
        [[UITabBarItem alloc] initWithTitle:@"模板" image:[UIImage systemImageNamed:@"doc.text.fill"] tag:MKTabTemplates],
        [[UITabBarItem alloc] initWithTitle:@"设置" image:[UIImage systemImageNamed:@"gearshape.fill"] tag:MKTabSettings],
    ];
    UITabBarAppearance *appearance = [UITabBarAppearance new];
    [appearance configureWithOpaqueBackground];
    appearance.backgroundColor = MKCardColor();
    appearance.shadowColor = MKColor(0xd6dfe9, 0x2c3544);
    bar.standardAppearance = appearance;
    bar.scrollEdgeAppearance = appearance;
    bar.translatesAutoresizingMaskIntoConstraints = NO;
    self.tabBar = bar;
    [self.view addSubview:bar];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.pageHost.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.pageHost.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.pageHost.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.pageHost.bottomAnchor constraintEqualToAnchor:bar.topAnchor],
        [bar.topAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-49],
        [bar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [bar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [bar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];
    [self selectTab:MKTabStatus];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    self.onScreen = YES;
}

- (void)viewWillDisappear:(BOOL)animated {
    self.onScreen = NO;
    [super viewWillDisappear:animated];
}

- (void)tabBar:(UITabBar *)tabBar didSelectItem:(UITabBarItem *)item {
    [self selectTab:(MKTab)item.tag];
}

- (void)selectTab:(MKTab)tab {
    UITabBarItem *item = self.tabBar.items[tab];
    self.tabBar.selectedItem = item;
    UIViewController *next = self.pages[tab];
    UIViewController *previous = self.currentPage;
    if (next == previous) return;

    self.navigationItem.searchController.active = NO;
    self.navigationItem.searchController = nil;
    self.navigationItem.rightBarButtonItem = nil;
    [previous willMoveToParentViewController:nil];
    [self addChildViewController:next];
    if (self.onScreen) {
        [previous beginAppearanceTransition:NO animated:NO];
        [next beginAppearanceTransition:YES animated:NO];
    }
    [previous.view removeFromSuperview];
    next.view.translatesAutoresizingMaskIntoConstraints = NO;
    [self.pageHost addSubview:next.view];
    [NSLayoutConstraint activateConstraints:@[
        [next.view.topAnchor constraintEqualToAnchor:self.pageHost.topAnchor],
        [next.view.bottomAnchor constraintEqualToAnchor:self.pageHost.bottomAnchor],
        [next.view.leadingAnchor constraintEqualToAnchor:self.pageHost.leadingAnchor],
        [next.view.trailingAnchor constraintEqualToAnchor:self.pageHost.trailingAnchor],
    ]];
    if (self.onScreen) {
        [previous endAppearanceTransition];
        [next endAppearanceTransition];
    }
    [previous removeFromParentViewController];
    [next didMoveToParentViewController:self];
    self.currentPage = next;

    self.navigationItem.title = item.title;
    self.navigationItem.hidesBackButton = tab != MKTabStatus;
    self.navigationItem.searchController = next.navigationItem.searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.navigationItem.rightBarButtonItem = next.navigationItem.rightBarButtonItem;
}

@end

@implementation MKSettingsListController

- (void)viewDidLoad {
    [super viewDidLoad];
    MKApplyTableAppearance(self.tableView);
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSDictionary *prefs = [MKConfig loadRawPreferences];
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return nil;
    id val = prefs[key];
    return val ?: [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    if (![[specifier propertyForKey:@"key"] isEqualToString:@"enabled"]) return;
    NSError *error = nil;
    if (![MKConfig setEnabled:value ? [value boolValue] : YES error:&error]) {
        [self reloadSpecifiers];
        [self showMessageTitle:@"保存失败" message:error.localizedDescription];
    }
}

- (void)showMessageTitle:(NSString *)title message:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)backupFullConfig {
    NSString *json = [MKConfig exportFullBackupJSON];
    if (json.length > 0) {
        [UIPasteboard generalPasteboard].string = json;
        [self showMessageTitle:@"已备份到剪贴板" message:@"包含所有自定义模板与单应用独立配置，可粘贴保存。"];
    } else {
        [self showMessageTitle:@"备份失败" message:@"无法序列化当前配置。"];
    }
}

- (void)restoreFullConfig {
    NSString *clip = [UIPasteboard generalPasteboard].string ?: @"";
    NSError *err = nil;
    if ([MKConfig importFullBackupFromJSON:clip error:&err]) {
        [self reloadSpecifiers];
        [self showMessageTitle:@"恢复成功" message:@"已恢复全部模板与应用配置，重启目标应用生效。"];
    } else {
        [self showMessageTitle:@"恢复失败" message:err.localizedDescription];
    }
}

- (void)resetConfig {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"重置全部配置"
                                                                   message:@"确定清空所有自定义模板与单应用伪装规则吗？"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定清空" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        NSError *error = nil;
        if ([MKConfig resetAllPreferencesWithError:&error]) {
            [self reloadSpecifiers];
        } else {
            [self showMessageTitle:@"重置失败" message:error.localizedDescription];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
