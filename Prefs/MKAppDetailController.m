// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <UIKit/UIKit.h>
#import "MKConfig.h"

@interface MKAppDetailController : UITableViewController
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic, strong) NSMutableDictionary *appCfg;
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
    [MKConfig saveAppConfig:self.appCfg forBundleID:self.bundleID];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 5;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return self.bundleID;
        case 1: return @"基础模板";
        case 2: return @"独立字段覆写（留空使用模板值）";
        case 3: return @"隐私标识 (IDFV / IDFA)";
        case 4: return @"快捷操作";
        default: return nil;
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 1;
        case 1: return 1;
        case 2: return 9;
        case 3: return 4;
        case 4: return 2;
        default: return 0;
    }
}

- (NSArray<NSDictionary<NSString *, NSString *> *> *)overrideFields {
    return @[
        @{@"key": @"machine", @"label": @"机型标识", @"placeholder": @"如 iPhone17,2"},
        @{@"key": @"systemVersion", @"label": @"系统版本", @"placeholder": @"如 18.2"},
        @{@"key": @"buildVersion", @"label": @"构建号", @"placeholder": @"如 22C152"},
        @{@"key": @"deviceName", @"label": @"设备名称", @"placeholder": @"如 iPhone 16 Pro Max"},
        @{@"key": @"memSizeGB", @"label": @"物理内存 (GB)", @"placeholder": @"如 8 或 12"},
        @{@"key": @"cpuCores", @"label": @"CPU 核心数", @"placeholder": @"如 6 或 10"},
        @{@"key": @"screenScale", @"label": @"屏幕缩放比", @"placeholder": @"如 2 或 3（留空不改）"},
        @{@"key": @"carrierKey", @"label": @"运营商预设", @"placeholder": @""},
        @{@"key": @"localeID", @"label": @"地区 / 时区", @"placeholder": @"如 zh_CN / Asia/Shanghai"}
    ];
}

- (NSString *)carrierTitleForKey:(NSString *)key {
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
        NSString *tplKey = self.appCfg[@"template"] ?: @"iphone16pm";
        NSDictionary *tpl = [MKConfig templateForKey:tplKey];
        cell.textLabel.text = @"绑定机型模板";
        cell.detailTextLabel.text = tpl[@"title"] ?: tplKey;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    if (indexPath.section == 2) {
        NSDictionary *meta = [self overrideFields][indexPath.row];
        NSString *key = meta[@"key"];
        cell.textLabel.text = meta[@"label"];
        if ([key isEqualToString:@"localeID"]) {
            NSString *loc = self.appCfg[@"localeID"] ?: @"";
            NSString *tz = self.appCfg[@"timeZoneID"] ?: @"";
            cell.detailTextLabel.text = (loc.length > 0 || tz.length > 0)
                ? [NSString stringWithFormat:@"%@ / %@", loc.length > 0 ? loc : @"-", tz.length > 0 ? tz : @"-"]
                : @"跟随系统";
        } else if ([key isEqualToString:@"carrierKey"]) {
            cell.detailTextLabel.text = [self carrierTitleForKey:self.appCfg[@"carrierKey"] ?: @""];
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
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择绑定模板"
                                                                       message:nil
                                                                preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSDictionary *tpl in [MKConfig allTemplates]) {
            NSString *key = tpl[@"key"];
            NSString *title = tpl[@"title"] ?: key;
            [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                self.appCfg[@"template"] = key;
                self.appCfg[@"enabled"] = @YES;
                [self saveNow];
                [self.tableView reloadData];
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = self.view;
        [self presentViewController:sheet animated:YES completion:nil];
        return;
    }

    if (indexPath.section == 2) {
        NSDictionary *meta = [self overrideFields][indexPath.row];
        NSString *key = meta[@"key"];

        if ([key isEqualToString:@"carrierKey"]) {
            UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"选择运营商预设"
                                                                           message:nil
                                                                    preferredStyle:UIAlertControllerStyleActionSheet];
            for (NSDictionary *cp in [MKConfig carrierPresets]) {
                [sheet addAction:[UIAlertAction actionWithTitle:cp[@"title"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                    NSString *ck = cp[@"key"];
                    if (ck.length > 0) self.appCfg[@"carrierKey"] = ck;
                    else [self.appCfg removeObjectForKey:@"carrierKey"];
                    [self saveNow];
                    [self.tableView reloadData];
                }]];
            }
            [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            sheet.popoverPresentationController.sourceView = self.view;
            [self presentViewController:sheet animated:YES completion:nil];
            return;
        }

        if ([key isEqualToString:@"localeID"]) {
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"地区与时区覆写"
                                                                           message:@"留空表示跟随系统"
                                                                    preferredStyle:UIAlertControllerStyleAlert];
            [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
                tf.placeholder = @"地区标识，如 zh_CN / en_US";
                tf.text = self.appCfg[@"localeID"] ?: @"";
            }];
            [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
                tf.placeholder = @"时区标识，如 Asia/Shanghai";
                tf.text = self.appCfg[@"timeZoneID"] ?: @"";
            }];
            [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
                NSString *loc = [alert.textFields[0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                NSString *tz = [alert.textFields[1].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (loc.length > 0) self.appCfg[@"localeID"] = loc; else [self.appCfg removeObjectForKey:@"localeID"];
                if (tz.length > 0) self.appCfg[@"timeZoneID"] = tz; else [self.appCfg removeObjectForKey:@"timeZoneID"];
                [self saveNow];
                [self.tableView reloadData];
            }]];
            [self presentViewController:alert animated:YES completion:nil];
            return;
        }

        UIAlertController *alert = [UIAlertController alertControllerWithTitle:meta[@"label"]
                                                                       message:@"留空表示继承模板值"
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.placeholder = meta[@"placeholder"];
            id val = self.appCfg[key];
            tf.text = val ? [NSString stringWithFormat:@"%@", val] : @"";
        }];
        [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            NSString *val = [alert.textFields[0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (val.length == 0) {
                [self.appCfg removeObjectForKey:key];
            } else if ([key isEqualToString:@"memSizeGB"] || [key isEqualToString:@"cpuCores"]) {
                self.appCfg[key] = @([val integerValue]);
            } else if ([key isEqualToString:@"screenScale"]) {
                self.appCfg[key] = @([val doubleValue]);
            } else {
                self.appCfg[key] = val;
            }
            [self saveNow];
            [self.tableView reloadData];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    if (indexPath.section == 3) {
        if (indexPath.row == 1) {
            self.appCfg[@"spoofIDFV"] = @YES;
            self.appCfg[@"idfvSalt"] = [[NSUUID UUID].UUIDString substringToIndex:8];
            [self saveNow];
            [self.tableView reloadData];
        } else if (indexPath.row == 3) {
            self.appCfg[@"spoofIDFA"] = @YES;
            self.appCfg[@"idfaSalt"] = [[NSUUID UUID].UUIDString substringToIndex:8];
            [self saveNow];
            [self.tableView reloadData];
        }
        return;
    }

    if (indexPath.section == 4 && indexPath.row == 1) {
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"移除此应用配置"
                                                                         message:@"确定移除该应用的独立伪装配置并恢复默认状态吗？"
                                                                  preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"移除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
            [MKConfig removeAppConfigForBundleID:self.bundleID];
            [self.navigationController popViewControllerAnimated:YES];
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
        [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            NSString *name = [alert.textFields[0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (name.length == 0) return;

            NSDictionary *baseTpl = [MKConfig templateForKey:self.appCfg[@"template"] ?: @"iphone16pm"] ?: @{};
            NSMutableDictionary *merged = [baseTpl mutableCopy];
            [merged removeObjectForKey:@"builtin"];
            merged[@"title"] = name;
            for (NSString *k in @[@"machine", @"hwModel", @"systemVersion", @"buildVersion", @"deviceName", @"memSizeGB", @"cpuCores", @"screenScale", @"localeID", @"timeZoneID", @"carrierKey"]) {
                if (self.appCfg[k]) merged[k] = self.appCfg[k];
            }
            [MKConfig saveCustomTemplate:merged forKey:name];
            self.appCfg[@"template"] = name;
            [self saveNow];
            [self.tableView reloadData];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

@end
