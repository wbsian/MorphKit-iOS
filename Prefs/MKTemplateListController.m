// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import "MKTemplateListController.h"
#import "MKConfig.h"

@interface MKTemplateListController () <UISearchResultsUpdating>
@property (nonatomic, strong) NSArray<NSDictionary<NSString *, id> *> *templates;
@property (nonatomic, copy) NSArray<NSArray<NSDictionary *> *> *visibleSections;
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, copy) NSString *selectedKey;
@property (nonatomic, copy) NSString *excludedKey;
@property (nonatomic, copy) MKTemplateSelectionHandler onSelect;
@end

@implementation MKTemplateListController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (instancetype)initWithSelectedKey:(NSString *)selectedKey excludedKey:(NSString *)excludedKey title:(NSString *)title onSelect:(MKTemplateSelectionHandler)onSelect {
    self = [self init];
    if (self) {
        _selectedKey = [selectedKey copy];
        _excludedKey = [excludedKey copy];
        _onSelect = [onSelect copy];
        self.title = title;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    if (!self.onSelect) {
        self.title = @"机型模板管理";
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                             target:self action:@selector(showActions)];
    }
    self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.searchController.searchResultsUpdater = self;
    self.searchController.obscuresBackgroundDuringPresentation = NO;
    self.searchController.searchBar.placeholder = @"搜索模板名称或机型";
    self.navigationItem.searchController = self.searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
    [self reloadTemplates];
}

- (void)reloadTemplates {
    self.templates = [MKConfig allTemplates];
    [self updateSearchResultsForSearchController:self.searchController];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *query = [searchController.searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSMutableArray *builtIn = [NSMutableArray array];
    NSMutableArray *custom = [NSMutableArray array];
    for (NSDictionary *tpl in self.templates) {
        if ([tpl[@"key"] isEqualToString:self.excludedKey]) continue;
        NSString *machine = tpl[@"machine"] ?: @"";
        if (query.length > 0 && ![tpl[@"title"] localizedCaseInsensitiveContainsString:query] &&
            ![machine localizedCaseInsensitiveContainsString:query]) continue;
        NSMutableArray *section = [tpl[@"builtin"] boolValue] ? builtIn : custom;
        [section addObject:tpl];
    }
    self.visibleSections = @[builtIn, custom];
    if (builtIn.count == 0 && custom.count == 0) {
        UILabel *empty = [UILabel new];
        empty.text = @"没有找到匹配的模板";
        empty.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        empty.adjustsFontForContentSizeCategory = YES;
        empty.textColor = [UIColor secondaryLabelColor];
        empty.textAlignment = NSTextAlignmentCenter;
        self.tableView.backgroundView = empty;
    } else {
        self.tableView.backgroundView = nil;
    }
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
        } else if (n == 0) {
            [self showToastTitle:@"没有新模板" message:@"剪贴板中的模板已存在，或模板列表为空。"];
        } else {
            [self showToastTitle:@"导入失败" message:err.localizedDescription];
        }
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"导出自定义模板 JSON 到剪贴板" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *json = [MKConfig exportCustomTemplatesJSON];
        if (json.length > 0) {
            [UIPasteboard generalPasteboard].string = json;
            [self showToastTitle:@"已复制到剪贴板" message:@"可直接备份或分享给其他设备导入"];
        } else {
            [self showToastTitle:@"导出失败" message:@"无法序列化当前模板。"];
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
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSArray<UITextField *> *fields = weakAlert.textFields;
        NSCharacterSet *whitespace = [NSCharacterSet whitespaceAndNewlineCharacterSet];
        NSString *name = [fields[0].text stringByTrimmingCharactersInSet:whitespace];
        NSString *machine = [fields[1].text stringByTrimmingCharactersInSet:whitespace];
        NSString *sysVer = [fields[2].text stringByTrimmingCharactersInSet:whitespace];
        NSString *build = [fields[3].text stringByTrimmingCharactersInSet:whitespace];
        NSString *hwSpec = [fields[4].text stringByTrimmingCharactersInSet:whitespace];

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
            NSArray<NSString *> *keys = @[@"memSizeGB", @"cpuCores"];
            BOOL valid = parts.count <= keys.count;
            BOOL hasValue = NO;
            for (NSUInteger index = 0; valid && index < parts.count; index++) {
                NSString *part = [parts[index] stringByTrimmingCharactersInSet:whitespace];
                if (part.length == 0) continue;
                NSNumber *number = [MKConfig validatedOverrideNumberForKey:keys[index] value:part];
                valid = number && number.longLongValue > 0;
                if (valid) {
                    tpl[keys[index]] = number;
                    hasValue = YES;
                }
            }
            if (!valid || !hasValue) {
                [self showToastTitle:@"数值无效" message:@"内存和 CPU 核数必须是有效的正整数，例如 8/6。"];
                return;
            }
        }

        NSError *error = nil;
        if ([MKConfig createCustomTemplate:tpl error:&error]) {
            [self reloadTemplates];
        } else {
            [self showToastTitle:@"保存失败" message:error.localizedDescription];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.visibleSections.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.visibleSections[section].count == 0) return nil;
    return section == 0 ? @"内置模板" : @"自定义模板";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.visibleSections[section].count;
}

- (NSDictionary *)templateAtIndexPath:(NSIndexPath *)indexPath {
    return self.visibleSections[indexPath.section][indexPath.row];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"MKTplCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID];
        cell.textLabel.adjustsFontForContentSizeCategory = YES;
        cell.textLabel.numberOfLines = 0;
        cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
        cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        cell.detailTextLabel.adjustsFontForContentSizeCategory = YES;
        cell.detailTextLabel.numberOfLines = 0;
    }

    NSDictionary *tpl = [self templateAtIndexPath:indexPath];
    cell.textLabel.text = tpl[@"title"];
    NSMutableArray<NSString *> *details = [NSMutableArray array];
    if ([tpl[@"machine"] length] > 0) [details addObject:tpl[@"machine"]];
    if ([tpl[@"systemVersion"] length] > 0) [details addObject:[NSString stringWithFormat:@"系统 %@", tpl[@"systemVersion"]]];
    if ([tpl[@"memSizeGB"] unsignedIntegerValue] > 0) [details addObject:[NSString stringWithFormat:@"%@ GB", tpl[@"memSizeGB"]]];
    if ([tpl[@"cpuCores"] unsignedIntegerValue] > 0) [details addObject:[NSString stringWithFormat:@"%@ 核", tpl[@"cpuCores"]]];
    cell.detailTextLabel.text = [details componentsJoinedByString:@" · "];
    BOOL selected = [tpl[@"key"] isEqualToString:self.selectedKey];
    cell.accessoryType = selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    cell.selectionStyle = self.onSelect ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    if (selected) cell.accessibilityTraits |= UIAccessibilityTraitSelected;
    else cell.accessibilityTraits &= ~UIAccessibilityTraitSelected;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!self.onSelect) return;
    NSError *error = nil;
    if (self.onSelect([self templateAtIndexPath:indexPath][@"key"], &error)) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self showToastTitle:@"操作失败" message:error.localizedDescription];
    }
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return !self.onSelect && ![[self templateAtIndexPath:indexPath][@"builtin"] boolValue];
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete) return;
    NSString *key = [self templateAtIndexPath:indexPath][@"key"];
    NSDictionary *prefs = [MKConfig loadRawPreferences];
    NSArray<NSString *> *bundleIDs = [MKConfig bundleIDsUsingTemplate:key preferences:prefs];
    BOOL isDefault = [prefs[@"defaultTemplate"] isEqualToString:key];
    if (bundleIDs.count == 0 && !isDefault) {
        [self deleteTemplate:key replacement:nil];
        return;
    }

    NSMutableArray<NSString *> *affected = [NSMutableArray array];
    if (isDefault) [affected addObject:@"默认模板"];
    NSUInteger shownCount = MIN(bundleIDs.count, 8);
    [affected addObjectsFromArray:[bundleIDs subarrayWithRange:NSMakeRange(0, shownCount)]];
    if (shownCount < bundleIDs.count) {
        [affected addObject:[NSString stringWithFormat:@"另有 %lu 个应用", (unsigned long)(bundleIDs.count - shownCount)]];
    }
    NSString *message = [NSString stringWithFormat:@"请选择替换模板后再删除。\n%@", [affected componentsJoinedByString:@"\n"]];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"替换并删除模板"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"选择替换模板" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        self.searchController.active = NO;
        MKTemplateListController *picker = [[MKTemplateListController alloc] initWithSelectedKey:nil excludedKey:key
                                                                                          title:@"替换并删除模板"
                                                                                       onSelect:^BOOL(NSString *replacement, NSError **error) {
            if (![MKConfig deleteCustomTemplateForKey:key replacement:replacement error:error]) return NO;
            [self reloadTemplates];
            return YES;
        }];
        [self.navigationController pushViewController:picker animated:YES];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)deleteTemplate:(NSString *)key replacement:(NSString *)replacement {
    NSError *error = nil;
    if ([MKConfig deleteCustomTemplateForKey:key replacement:replacement error:&error]) {
        [self reloadTemplates];
    } else {
        [self showToastTitle:@"删除失败" message:error.localizedDescription];
    }
}

@end
