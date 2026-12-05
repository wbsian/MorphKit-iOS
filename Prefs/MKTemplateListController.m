// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <UIKit/UIKit.h>
#import "MKConfig.h"

@interface MKTemplateListController : UITableViewController
@property (nonatomic, strong) NSArray<NSDictionary<NSString *, id> *> *templates;
@end

@implementation MKTemplateListController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"机型模板管理";
    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                            target:self
                                                                            action:@selector(showActions)];
    self.navigationItem.rightBarButtonItem = addBtn;
    [self reloadTemplates];
}

- (void)reloadTemplates {
    self.templates = [MKConfig allTemplates];
    [self.tableView reloadData];
}

- (void)showToastTitle:(NSString *)title message:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)showActions {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"模板操作"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"新建自定义模板" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        [self promptNewTemplate];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"从剪贴板导入 JSON 模板" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *clip = [UIPasteboard generalPasteboard].string ?: @"";
        NSError *err = nil;
        NSInteger n = [MKConfig importCustomTemplatesFromJSON:clip error:&err];
        if (n > 0) {
            [self reloadTemplates];
            [self showToastTitle:@"导入成功" message:[NSString stringWithFormat:@"已导入 %ld 个自定义模板", (long)n]];
        } else {
            [self showToastTitle:@"导入失败" message:@"剪贴板不是有效的 MorphKit JSON 模板格式"];
        }
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"导出自定义模板 JSON 到剪贴板" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *json = [MKConfig exportCustomTemplatesJSON];
        if (json.length > 0) {
            [UIPasteboard generalPasteboard].string = json;
            [self showToastTitle:@"已复制到剪贴板" message:@"可直接备份或分享给其他设备导入"];
        }
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)promptNewTemplate {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"新建自定义模板"
                                                                   message:@"填写机型标识与系统版本"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"模板名称（如 my_iphone16）"; }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"机型标识（如 iPhone17,2）"; }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"系统版本（如 18.2）"; }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"构建号（如 22C152）"; }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"内存 GB / CPU 核数（如 8/6，可选）"; }];

    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *name = [alert.textFields[0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *machine = [alert.textFields[1].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *sysVer = [alert.textFields[2].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *build = [alert.textFields[3].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *hwSpec = [alert.textFields[4].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

        if (name.length == 0 || machine.length == 0) {
            [self showToastTitle:@"字段不完整" message:@"模板名称和机型标识不能为空"];
            return;
        }
        NSMutableDictionary *tpl = [@{
            @"title": name,
            @"machine": machine,
            @"deviceName": name
        } mutableCopy];
        if (sysVer.length > 0) tpl[@"systemVersion"] = sysVer;
        if (build.length > 0) tpl[@"buildVersion"] = build;
        if (hwSpec.length > 0) {
            NSArray<NSString *> *parts = [hwSpec componentsSeparatedByString:@"/"];
            if (parts.count > 0 && [parts[0] integerValue] > 0) tpl[@"memSizeGB"] = @([parts[0] integerValue]);
            if (parts.count > 1 && [parts[1] integerValue] > 0) tpl[@"cpuCores"] = @([parts[1] integerValue]);
        }

        [MKConfig saveCustomTemplate:tpl forKey:name];
        [self reloadTemplates];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.templates.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"MKTplCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID];
        cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
        cell.detailTextLabel.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular];
    }

    NSDictionary *tpl = self.templates[indexPath.row];
    BOOL builtin = [tpl[@"builtin"] boolValue];
    cell.textLabel.text = [NSString stringWithFormat:@"%@%@", tpl[@"title"] ?: tpl[@"key"], builtin ? @" (内置)" : @""];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · iOS %@ · %@GB · %@核",
                                 tpl[@"machine"] ?: @"--",
                                 tpl[@"systemVersion"] ?: @"--",
                                 tpl[@"memSizeGB"] ?: @"-",
                                 tpl[@"cpuCores"] ?: @"-"];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *tpl = self.templates[indexPath.row];
    return ![tpl[@"builtin"] boolValue];
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        NSDictionary *tpl = self.templates[indexPath.row];
        [MKConfig deleteCustomTemplateForKey:tpl[@"key"]];
        [self reloadTemplates];
    }
}

@end
