// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <UIKit/UIKit.h>
#import "MKAppData.h"
#import "MKConfig.h"
#import "MKTemplateListController.h"

@interface MKAppDetailController : UITableViewController
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic, strong) NSMutableDictionary *appCfg;
@property (nonatomic, assign) BOOL resettingAppData;
- (instancetype)initWithBundleID:(NSString *)bundleID appName:(NSString *)appName;
@end

@implementation MKAppDetailController

- (instancetype)initWithBundleID:(NSString *)bundleID appName:(NSString *)appName {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _bundleID = [bundleID copy];
        _appName = [appName copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.appName.length > 0 ? self.appName : self.bundleID;
    self.appCfg = [MKConfig appConfigForBundleID:self.bundleID];
}

- (void)saveNow {
    NSError *error = nil;
    if (![MKConfig saveAppConfig:self.appCfg forBundleID:self.bundleID error:&error]) {
        self.appCfg = [MKConfig appConfigForBundleID:self.bundleID];
        [self showMessageTitle:@"保存失败" message:error.localizedDescription];
    }
    [self.tableView reloadData];
}

- (void)showMessageTitle:(NSString *)title message:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 6;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return self.bundleID;
        case 1: return @"基础模板";
        case 2: return @"独立字段覆写（留空使用模板值）";
        case 3: return @"隐私标识 (IDFV / IDFA)";
        case 4: return @"快捷操作";
        case 5: return @"应用本地数据";
        default: return nil;
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 1;
        case 1: return 1;
        case 2: return self.overrideFields.count;
        case 3: return 4;
        case 4: return 2;
        case 5: return 1;
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return section == 5 ? @"保留 App 安装，清除独立容器中的本地数据。" : nil;
}

- (NSArray<NSDictionary<NSString *, NSString *> *> *)overrideFields {
    return @[
        @{@"key": @"machine", @"label": @"机型标识", @"placeholder": @"如 iPhone17,2"},
        @{@"key": @"systemVersion", @"label": @"系统版本", @"placeholder": @"如 18.2"},
        @{@"key": @"buildVersion", @"label": @"构建号", @"placeholder": @"如 22C152"},
        @{@"key": @"deviceName", @"label": @"设备名称", @"placeholder": @"如 iPhone 16 Pro Max"},
        @{@"key": @"memSizeGB", @"label": @"物理内存 (GB)", @"placeholder": @"如 8 或 12"},
        @{@"key": @"cpuCores", @"label": @"CPU 核心数", @"placeholder": @"如 6 或 10"},
        @{@"key": @"screenScale", @"label": @"屏幕缩放比", @"placeholder": @"如 2 或 3"},
        @{@"key": @"carrierKey", @"label": @"运营商预设", @"placeholder": @""},
        @{@"key": @"localeID", @"label": @"地区", @"placeholder": @"如 zh_CN"},
        @{@"key": @"timeZoneID", @"label": @"时区", @"placeholder": @"如 Asia/Shanghai"}
    ];
}

- (NSString *)carrierTitleForKey:(NSString *)key {
    if (!key) return @"继承模板";
    if (key.length == 0) return @"跟随系统";
    for (NSDictionary *cp in [MKConfig carrierPresets]) {
        if ([cp[@"key"] isEqualToString:key]) {
            return cp[@"title"];
        }
    }
    return key;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];

    if (indexPath.section == 0) {
        cell.textLabel.text = @"为该应用启用伪装";
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [self.appCfg[@"enabled"] boolValue];
        [sw addTarget:self action:@selector(enabledChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    if (indexPath.section == 1) {
        NSDictionary *prefs = [MKConfig loadRawPreferences];
        NSDictionary *templates = [MKConfig templatesByKeyForPreferences:prefs];
        NSDictionary *tpl = [MKConfig templateForAppConfig:self.appCfg preferences:prefs templatesByKey:templates];
        cell.textLabel.text = @"绑定机型模板";
        cell.detailTextLabel.text = tpl[@"title"];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    if (indexPath.section == 2) {
        NSDictionary *meta = [self overrideFields][indexPath.row];
        NSString *key = meta[@"key"];
        cell.textLabel.text = meta[@"label"];
        if ([key isEqualToString:@"localeID"] || [key isEqualToString:@"timeZoneID"]) {
            NSString *value = self.appCfg[key];
            cell.detailTextLabel.text = value ? (value.length > 0 ? value : @"跟随系统") : @"继承模板";
        } else if ([key isEqualToString:@"carrierKey"]) {
            cell.detailTextLabel.text = [self carrierTitleForKey:self.appCfg[@"carrierKey"]];
        } else {
            id val = self.appCfg[key];
            NSString *str = val ? [NSString stringWithFormat:@"%@", val] : @"";
            cell.detailTextLabel.text = str.length > 0 ? str : @"跟随模板";
        }
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    if (indexPath.section == 3) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"独立伪装 IDFV";
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = [self.appCfg[@"spoofIDFV"] boolValue];
            [sw addTarget:self action:@selector(idfvSwitchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"随机刷新该应用 IDFV";
            cell.textLabel.textColor = [UIColor systemBlueColor];
            cell.detailTextLabel.text = self.appCfg[@"idfvSalt"] ?: @"默认";
        } else if (indexPath.row == 2) {
            cell.textLabel.text = @"独立伪装 IDFA";
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = [self.appCfg[@"spoofIDFA"] boolValue];
            [sw addTarget:self action:@selector(idfaSwitchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else {
            cell.textLabel.text = @"随机刷新该应用 IDFA";
            cell.textLabel.textColor = [UIColor systemBlueColor];
            cell.detailTextLabel.text = self.appCfg[@"idfaSalt"] ?: @"默认";
        }
        return cell;
    }

    if (indexPath.section == 4) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"将当前配置另存为新模板";
            cell.textLabel.textColor = [UIColor systemBlueColor];
        } else {
            cell.textLabel.text = @"移除此应用配置";
            cell.textLabel.textColor = [UIColor systemRedColor];
        }
        cell.textLabel.textAlignment = NSTextAlignmentCenter;
        return cell;
    }

    if (indexPath.section == 5) {
        cell.textLabel.text = self.resettingAppData ? @"正在重置…" : @"恢复首次启动状态";
        cell.textLabel.textColor = self.resettingAppData ? [UIColor secondaryLabelColor] : [UIColor systemRedColor];
        cell.textLabel.textAlignment = NSTextAlignmentCenter;
        if (self.resettingAppData) {
            UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
            [spinner startAnimating];
            cell.accessoryView = spinner;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
        return cell;
    }

    return cell;
}

- (void)enabledChanged:(UISwitch *)sw {
    self.appCfg[@"enabled"] = @(sw.isOn);
    [self saveNow];
}

- (void)idfvSwitchChanged:(UISwitch *)sw {
    self.appCfg[@"spoofIDFV"] = @(sw.isOn);
    [self saveNow];
}

- (void)idfaSwitchChanged:(UISwitch *)sw {
    self.appCfg[@"spoofIDFA"] = @(sw.isOn);
    [self saveNow];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section == 1) {
        NSDictionary *prefs = [MKConfig loadRawPreferences];
        NSDictionary *templates = [MKConfig templatesByKeyForPreferences:prefs];
        NSDictionary *current = [MKConfig templateForAppConfig:self.appCfg preferences:prefs templatesByKey:templates];
        MKTemplateListController *picker = [[MKTemplateListController alloc] initWithSelectedKey:current[@"key"]
                                                                                   excludedKey:nil
                                                                                         title:@"绑定机型模板"
                                                                                      onSelect:^BOOL(NSString *key, NSError **error) {
            NSMutableDictionary *updated = [self.appCfg mutableCopy];
            updated[@"template"] = key;
            updated[@"enabled"] = @YES;
            if (![MKConfig saveAppConfig:updated forBundleID:self.bundleID error:error]) return NO;
            self.appCfg = updated;
            [self.tableView reloadData];
            return YES;
        }];
        [self.navigationController pushViewController:picker animated:YES];
        return;
    }

    if (indexPath.section == 2) {
        NSDictionary *meta = [self overrideFields][indexPath.row];
        NSString *key = meta[@"key"];

        if ([key isEqualToString:@"carrierKey"]) {
            UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择运营商预设"
                                                                           message:nil
                                                                    preferredStyle:UIAlertControllerStyleActionSheet];
            [sheet addAction:[UIAlertAction actionWithTitle:@"继承模板" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                [self.appCfg removeObjectForKey:key];
                [self saveNow];
            }]];
            for (NSDictionary *cp in [MKConfig carrierPresets]) {
                [sheet addAction:[UIAlertAction actionWithTitle:cp[@"title"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                    self.appCfg[key] = cp[@"key"];
                    [self saveNow];
                }]];
            }
            [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            sheet.popoverPresentationController.sourceView = self.view;
            [self presentViewController:sheet animated:YES completion:nil];
            return;
        }

        BOOL isTimeZone = [key isEqualToString:@"timeZoneID"];
        BOOL canFollowSystem = isTimeZone || [key isEqualToString:@"localeID"];
        BOOL isInteger = [key isEqualToString:@"memSizeGB"] || [key isEqualToString:@"cpuCores"];
        BOOL isScale = [key isEqualToString:@"screenScale"];
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:meta[@"label"]
                                                                       message:canFollowSystem ? @"留空保存为跟随系统。" : @"留空表示继承模板值。"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.placeholder = meta[@"placeholder"];
            id val = self.appCfg[key];
            tf.text = val ? [NSString stringWithFormat:@"%@", val] : @"";
            if (isInteger) tf.keyboardType = UIKeyboardTypeNumberPad;
            if (isScale) tf.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        }];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        if (canFollowSystem) {
            [alert addAction:[UIAlertAction actionWithTitle:@"继承模板" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                [self.appCfg removeObjectForKey:key];
                [self saveNow];
            }]];
        }
        __weak UIAlertController *weakAlert = alert;
        [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            NSString *val = [weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
            if (val.length == 0 && !canFollowSystem) {
                [self.appCfg removeObjectForKey:key];
            } else if (isInteger || isScale) {
                NSNumber *number = [MKConfig validatedOverrideNumberForKey:key value:val];
                if (!number || number.doubleValue <= 0) {
                    [self showMessageTitle:@"数值无效" message:isInteger ? @"请输入有效的正整数，或留空继承模板。" : @"请输入大于零的有限数值，或留空继承模板。"];
                    return;
                }
                self.appCfg[key] = number;
            } else {
                if (isTimeZone && val.length > 0 && ![NSTimeZone timeZoneWithName:val]) {
                    [self showMessageTitle:@"时区无效" message:@"请输入有效的时区标识，例如 Asia/Shanghai。"];
                    return;
                }
                self.appCfg[key] = val;
            }
            [self saveNow];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    if (indexPath.section == 3) {
        if (indexPath.row == 1) {
            self.appCfg[@"spoofIDFV"] = @YES;
            self.appCfg[@"idfvSalt"] = [[NSUUID UUID].UUIDString substringToIndex:8];
            [self saveNow];
        } else if (indexPath.row == 3) {
            self.appCfg[@"spoofIDFA"] = @YES;
            self.appCfg[@"idfaSalt"] = [[NSUUID UUID].UUIDString substringToIndex:8];
            [self saveNow];
        }
        return;
    }

    if (indexPath.section == 4 && indexPath.row == 1) {
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"移除此应用配置"
                                                                         message:@"确定移除该应用的独立伪装配置并恢复默认状态吗？"
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"移除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
            NSError *error = nil;
            if ([MKConfig removeAppConfigForBundleID:self.bundleID error:&error]) {
                [self.navigationController popViewControllerAnimated:YES];
            } else {
                [self showMessageTitle:@"移除失败" message:error.localizedDescription];
            }
        }]];
        [self presentViewController:confirm animated:YES completion:nil];
        return;
    }

    if (indexPath.section == 4 && indexPath.row == 0) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"另存为新模板"
                                                                       message:@"输入新模板名称"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.placeholder = @"如 custom_device_1";
        }];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        __weak UIAlertController *weakAlert = alert;
        [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            NSString *name = [weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (name.length == 0) {
                [self showMessageTitle:@"字段不完整" message:@"请输入模板名称。"];
                return;
            }
            NSError *error = nil;
            if ([MKConfig saveAppConfig:self.appCfg forBundleID:self.bundleID asTemplateNamed:name error:&error]) {
                self.appCfg = [MKConfig appConfigForBundleID:self.bundleID];
                [self.tableView reloadData];
            } else {
                [self showMessageTitle:@"保存失败" message:error.localizedDescription];
            }
        }]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    if (indexPath.section == 5) {
        [self confirmAppReset];
    }
}

- (void)confirmAppReset {
    if (self.resettingAppData) return;
    NSString *bundleID = self.bundleID;
    NSString *message = [NSString stringWithFormat:@"%@\n%@\n\n重置将尝试关闭 App，并永久删除其独立容器内的文件、缓存和偏好。App 会保持安装。钥匙串、共享容器或云端数据仍可能恢复登录状态。", self.title, bundleID];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"恢复首次启动状态？"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"重置 App 本地数据" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        self.resettingAppData = YES;
        [self.tableView reloadData];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSError *error = nil;
            BOOL reset = [MKAppData resetForFirstLaunchForBundleID:bundleID error:&error];
            dispatch_async(dispatch_get_main_queue(), ^{
                self.resettingAppData = NO;
                [self.tableView reloadData];
                if (self.view.window && self.navigationController.topViewController == self) {
                    if (reset) {
                        [self showAppResetResultForBundleID:bundleID];
                    } else {
                        [self showMessageTitle:@"重置未完成" message:error.localizedDescription];
                    }
                }
            });
        });
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showAppResetResultForBundleID:(NSString *)bundleID {
    UIAlertController *result = [UIAlertController alertControllerWithTitle:@"本地数据已重置"
                                                                    message:self.title
                                                             preferredStyle:UIAlertControllerStyleAlert];
    [result addAction:[UIAlertAction actionWithTitle:@"完成" style:UIAlertActionStyleCancel handler:nil]];
    [result addAction:[UIAlertAction actionWithTitle:@"打开 App" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        if (![MKAppData openAppForBundleID:bundleID]) {
            [self showMessageTitle:@"无法打开 App" message:@"请返回主屏幕，手动打开该 App。"];
        }
    }]];
    [self presentViewController:result animated:YES completion:nil];
}

@end
