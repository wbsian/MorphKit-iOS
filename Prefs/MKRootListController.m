// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>
#import "MKConfig.h"

@interface MKRootListController : PSListController
@end

@implementation MKRootListController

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
