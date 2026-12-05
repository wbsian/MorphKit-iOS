// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 sian (MorphKit-iOS)

#import <UIKit/UIKit.h>
#import "MKConfig.h"

@interface MKAppDetailController : UITableViewController
- (instancetype)initWithBundleID:(NSString *)bundleID appName:(NSString *)appName;
@end

@interface MKAppItem : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *displayName;
@end

@implementation MKAppItem
@end

@interface MKAppListController : UITableViewController <UISearchResultsUpdating>
@property (nonatomic, strong) NSArray<MKAppItem *> *allApps;
@property (nonatomic, strong) NSArray<MKAppItem *> *filteredApps;
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, copy) NSDictionary *preferences;
@property (nonatomic, copy) NSDictionary *templatesByKey;
@end

@implementation MKAppListController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"应用独立配置";
    self.tableView.tableFooterView = [UIView new];

    self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.searchController.searchResultsUpdater = self;
    self.searchController.obscuresBackgroundDuringPresentation = NO;
    self.searchController.searchBar.placeholder = @"搜索应用名或 Bundle ID";
    self.navigationItem.searchController = self.searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;

    [self loadInstalledUserApps];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self sortAndReload];
}

- (void)loadInstalledUserApps {
    NSMutableArray<MKAppItem *> *list = [NSMutableArray array];
    Class wsClass = NSClassFromString(@"LSApplicationWorkspace");
    if (wsClass) {
        SEL defaultSel = NSSelectorFromString(@"defaultWorkspace");
        SEL allAppsSel = NSSelectorFromString(@"allInstalledApplications");
        if ([wsClass respondsToSelector:defaultSel]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            id workspace = [wsClass performSelector:defaultSel];
            NSArray *proxies = [workspace respondsToSelector:allAppsSel] ? [workspace performSelector:allAppsSel] : @[];
#pragma clang diagnostic pop
            for (id proxy in proxies) {
                NSString *appType = [proxy valueForKey:@"applicationType"];
                if (![appType isEqualToString:@"User"]) continue;
                NSString *bid = [proxy valueForKey:@"applicationIdentifier"];
                if (bid.length == 0) continue;
                NSString *name = [proxy valueForKey:@"localizedName"];
                if (name.length == 0) name = bid;

                MKAppItem *item = [[MKAppItem alloc] init];
                item.bundleID = bid;
                item.displayName = name;
                [list addObject:item];
            }
        }
    }
    self.allApps = list;
}

- (void)sortAndReload {
    self.preferences = [MKConfig loadRawPreferences];
    self.templatesByKey = [MKConfig templatesByKeyForPreferences:self.preferences];
    NSDictionary *appsMap = self.preferences[@"apps"];

    self.allApps = [self.allApps sortedArrayUsingComparator:^NSComparisonResult(MKAppItem *a, MKAppItem *b) {
        BOOL aOn = [appsMap[a.bundleID][@"enabled"] boolValue];
        BOOL bOn = [appsMap[b.bundleID][@"enabled"] boolValue];
        if (aOn != bOn) return aOn ? NSOrderedAscending : NSOrderedDescending;
        return [a.displayName localizedCaseInsensitiveCompare:b.displayName];
    }];

    [self updateSearchResultsForSearchController:self.searchController];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *q = [searchController.searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (q.length == 0) {
        self.filteredApps = self.allApps;
    } else {
        NSMutableArray<MKAppItem *> *matched = [NSMutableArray array];
        for (MKAppItem *item in self.allApps) {
            if ([item.displayName rangeOfString:q options:NSCaseInsensitiveSearch].location != NSNotFound ||
                [item.bundleID rangeOfString:q options:NSCaseInsensitiveSearch].location != NSNotFound) {
                [matched addObject:item];
            }
        }
        self.filteredApps = matched;
    }
    if (self.filteredApps.count == 0) {
        UILabel *empty = [UILabel new];
        empty.text = q.length > 0 ? @"没有找到匹配的应用" : @"没有可配置的已安装应用";
        empty.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        empty.adjustsFontForContentSizeCategory = YES;
        empty.textColor = [UIColor secondaryLabelColor];
        empty.textAlignment = NSTextAlignmentCenter;
        empty.numberOfLines = 0;
        self.tableView.backgroundView = empty;
    } else {
        self.tableView.backgroundView = nil;
    }
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.filteredApps.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellID = @"MKAppRowCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID];
        cell.textLabel.adjustsFontForContentSizeCategory = YES;
        cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        cell.detailTextLabel.adjustsFontForContentSizeCategory = YES;
        cell.detailTextLabel.numberOfLines = 0;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }

    MKAppItem *item = self.filteredApps[indexPath.row];
    NSDictionary *apps = self.preferences[@"apps"];
    NSDictionary *cfg = apps[item.bundleID];
    BOOL enabled = [cfg[@"enabled"] boolValue];

    cell.textLabel.text = item.displayName;
    if (enabled) {
        NSDictionary *tpl = [MKConfig templateForAppConfig:cfg preferences:self.preferences templatesByKey:self.templatesByKey];
        NSString *machine = [cfg[@"machine"] length] > 0 ? cfg[@"machine"] : (tpl[@"machine"] ?: tpl[@"title"]);
        cell.detailTextLabel.text = [NSString stringWithFormat:@"已启用 · %@\n%@", machine, item.bundleID];
    } else {
        cell.detailTextLabel.text = item.bundleID;
    }
    cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    MKAppItem *item = self.filteredApps[indexPath.row];
    MKAppDetailController *detail = [[MKAppDetailController alloc] initWithBundleID:item.bundleID appName:item.displayName];
    [self.navigationController pushViewController:detail animated:YES];
}

@end
