// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import "MKTemplateListController.h"
#import "MKAppearance.h"
#import "MKConfig.h"
#import "MKManualConfigController.h"

@interface MKTemplateListController () <UISearchResultsUpdating>
@property (nonatomic, strong) NSArray<NSDictionary<NSString *, id> *> *templates;
@property (nonatomic, copy) NSArray<NSArray<NSDictionary *> *> *visibleSections;
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, copy) NSString *selectedKey;
@property (nonatomic, copy) NSString *excludedKey;
@property (nonatomic, copy) MKTemplateSelectionHandler onSelect;
@property (nonatomic, assign) BOOL choosingBase;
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

- (instancetype)initForChoosingBaseWithSelectedKey:(NSString *)selectedKey onSelect:(MKTemplateSelectionHandler)onSelect {
    self = [self initWithSelectedKey:selectedKey excludedKey:nil title:@"选择起始模板" onSelect:onSelect];
    if (self) _choosingBase = YES;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    MKApplyTableAppearance(self.tableView);
    if (!self.onSelect) {
        self.title = @"机型模板管理";
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] style:UIBarButtonItemStylePlain
                   target:self action:@selector(showActions)];
        self.navigationItem.rightBarButtonItem.accessibilityLabel = @"导入或导出模板";
    }
    self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.searchController.searchResultsUpdater = self;
    self.searchController.obscuresBackgroundDuringPresentation = NO;
    self.searchController.searchBar.placeholder = @"搜索模板名称或机型";
    self.navigationItem.searchController = self.searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
    if (!self.excludedKey && !self.choosingBase) {
        [self addCreateTemplateHeader];
    }
}

- (void)addCreateTemplateHeader {
    UIButtonConfiguration *configuration = [UIButtonConfiguration tintedButtonConfiguration];
    configuration.title = @"新建自定义模板";
    configuration.image = [UIImage systemImageNamed:@"plus"];
    configuration.imagePadding = 8;
    UIButton *button = [UIButton buttonWithConfiguration:configuration primaryAction:nil];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button addTarget:self action:@selector(openNewTemplate) forControlEvents:UIControlEventTouchUpInside];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 62)];
    [header addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.leadingAnchor constraintEqualToAnchor:header.layoutMarginsGuide.leadingAnchor],
        [button.trailingAnchor constraintEqualToAnchor:header.layoutMarginsGuide.trailingAnchor],
        [button.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [button.heightAnchor constraintGreaterThanOrEqualToConstant:44],
    ]];
    self.tableView.tableHeaderView = header;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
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
    self.visibleSections = @[custom, builtIn];
    if (builtIn.count == 0 && custom.count == 0) {
        UILabel *empty = [UILabel new];
        empty.text = @"没有找到匹配的模板";
        empty.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        empty.adjustsFontForContentSizeCategory = YES;
        empty.textColor = MKSecondaryTextColor();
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

- (void)openNewTemplate {
    self.searchController.active = NO;
    self.searchController.searchBar.text = @"";
    MKManualConfigController *editor = [[MKManualConfigController alloc] initForTemplate:nil];
    [self.navigationController pushViewController:editor animated:YES];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.visibleSections.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.visibleSections[section].count == 0) return nil;
    return section == 0 ? @"自定义模板" : @"内置模板";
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
        cell.backgroundColor = MKCardColor();
        cell.imageView.image = [UIImage systemImageNamed:@"doc.text.fill"];
        cell.imageView.tintColor = MKAccentColor();
        cell.textLabel.adjustsFontForContentSizeCategory = YES;
        cell.textLabel.numberOfLines = 0;
        cell.detailTextLabel.textColor = MKSecondaryTextColor();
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
    cell.accessoryType = self.onSelect
        ? (selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone)
        : UITableViewCellAccessoryDisclosureIndicator;
    if (selected) cell.accessibilityTraits |= UIAccessibilityTraitSelected;
    else cell.accessibilityTraits &= ~UIAccessibilityTraitSelected;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *template = [self templateAtIndexPath:indexPath];
    if (!self.onSelect) {
        self.searchController.active = NO;
        MKManualConfigController *editor = [[MKManualConfigController alloc] initForTemplate:template];
        [self.navigationController pushViewController:editor animated:YES];
        return;
    }
    NSError *error = nil;
    if (self.onSelect(template[@"key"], &error)) {
        self.searchController.active = NO;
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
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"选择替换模板" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf.searchController.active = NO;
        MKTemplateListController *picker = [[MKTemplateListController alloc] initWithSelectedKey:nil excludedKey:key
                                                                                          title:@"替换并删除模板"
                                                                                       onSelect:^BOOL(NSString *replacement, NSError **error) {
            __strong typeof(weakSelf) innerSelf = weakSelf;
            if (![MKConfig deleteCustomTemplateForKey:key replacement:replacement error:error]) return NO;
            [innerSelf reloadTemplates];
            return YES;
        }];
        [strongSelf.navigationController pushViewController:picker animated:YES];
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
