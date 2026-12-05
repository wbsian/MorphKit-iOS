// SPDX-License-Identifier: GPL-3.0-or-later

#import "MKManualConfigController.h"
#import "MKAppearance.h"
#import "MKConfig.h"
#import "MKTemplateListController.h"

@interface MKManualConfigController () <UITextFieldDelegate>
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *templateKey;
@property (nonatomic, copy) NSString *baseKey;
@property (nonatomic, copy) NSString *carrierKey;
@property (nonatomic, copy) NSDictionary *configuration;
@property (nonatomic, copy) NSArray<NSArray<NSString *> *> *fields;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UITextField *> *inputs;
@property (nonatomic, strong) UIButton *baseButton;
@property (nonatomic, strong) UIButton *carrierButton;
@property (nonatomic, strong) UIScrollView *formScrollView;
@property (nonatomic, weak) UITextField *activeInput;
@property (nonatomic, assign) CGFloat previousViewportHeight;
@end

@implementation MKManualConfigController

- (instancetype)initWithBundleID:(NSString *)bundleID configuration:(NSDictionary *)configuration {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _bundleID = [bundleID copy];
        _configuration = [configuration copy];
    }
    return self;
}

- (instancetype)initForTemplate:(NSDictionary *)template {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _configuration = [template copy];
        if ([template[@"builtin"] boolValue]) {
            _baseKey = [template[@"key"] copy];
        } else {
            _templateKey = [template[@"key"] copy];
        }
        _carrierKey = [template[@"carrierKey"] copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    BOOL templateMode = self.bundleID == nil;
    BOOL creatingTemplate = templateMode && self.templateKey == nil;
    self.title = templateMode ? (creatingTemplate ? @"新建自定义模板" : @"编辑自定义模板") : @"手动配置";
    BOOL enabled = [self.configuration[@"enabled"] boolValue];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:templateMode || enabled ? @"保存" : @"保存并启用"
                style:UIBarButtonItemStyleDone target:self action:@selector(saveTapped)];
    self.view.backgroundColor = MKSurfaceColor();
    self.view.tintColor = MKAccentColor();
    self.inputs = [NSMutableDictionary dictionary];
    self.fields = @[
        @[@"machine", @"机型标识", @"如 iPhone17,2"],
        @[@"hwModel", @"硬件型号", @"如 D94AP"],
        @[@"deviceName", @"设备名称", @"如 iPhone 16 Pro Max"],
        @[@"systemVersion", @"系统版本", @"如 18.2"],
        @[@"buildVersion", @"构建号", @"如 22C152"],
        @[@"memSizeGB", @"物理内存 (GB)", @"如 8"],
        @[@"cpuCores", @"CPU 核心数", @"如 6"],
        @[@"screenScale", @"屏幕缩放比", @"如 3"],
    ];
    NSDictionary *base = nil;
    if (templateMode) {
        self.fields = [@[@[@"title", @"模板名称", @"如 我的 iPhone"]] arrayByAddingObjectsFromArray:self.fields];
        self.fields = [self.fields arrayByAddingObjectsFromArray:@[
            @[@"localeID", @"地区与语言", @"如 zh_CN"],
            @[@"timeZoneID", @"时区", @"如 Asia/Shanghai"],
        ]];
    } else {
        NSDictionary *prefs = [MKConfig loadRawPreferences];
        NSDictionary *templates = [MKConfig templatesByKeyForPreferences:prefs];
        base = [MKConfig templateForAppConfig:self.configuration preferences:prefs templatesByKey:templates];
    }

    UIScrollView *scroll = [UIScrollView new];
    scroll.alwaysBounceVertical = YES;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.formScrollView = scroll;
    [self.view addSubview:scroll];

    UILabel *help = [UILabel new];
    if (creatingTemplate) {
        help.text = @"模板名称和机型标识必填。";
    } else if (templateMode) {
        help.text = @"已绑定的 App 重启后读取更新后的模板。";
    } else {
        help.text = @"留空时继承模板值。保存后请重新打开目标 App。";
    }
    help.numberOfLines = 0;
    help.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    help.adjustsFontForContentSizeCategory = YES;
    help.textColor = MKSecondaryTextColor();
    UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:@[help]];
    content.axis = UILayoutConstraintAxisVertical;
    content.spacing = 16;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:content];

    UIStackView *group = nil;
    for (NSArray<NSString *> *field in self.fields) {
        NSString *key = field[0];
        NSString *label = field[1];
        NSString *sectionTitle = nil;
        if ([key isEqualToString:@"title"]) sectionTitle = @"模板信息";
        if ([key isEqualToString:@"machine"]) sectionTitle = @"设备与系统";
        if ([key isEqualToString:@"memSizeGB"]) sectionTitle = @"硬件参数";
        if ([key isEqualToString:@"localeID"]) sectionTitle = @"地区与运营商";
        if (sectionTitle) {
            group = [self addSectionWithTitle:sectionTitle toContent:content];
        }
        if (creatingTemplate && [key isEqualToString:@"title"]) {
            UIButtonConfiguration *choice = [UIButtonConfiguration tintedButtonConfiguration];
            choice.title = @"从已有模板填充";
            choice.subtitle = self.baseKey ? self.configuration[@"title"] : nil;
            choice.image = [UIImage systemImageNamed:@"doc.on.doc"];
            choice.imagePadding = 8;
            choice.titleLineBreakMode = NSLineBreakByWordWrapping;
            choice.subtitleLineBreakMode = NSLineBreakByWordWrapping;
            self.baseButton = [UIButton buttonWithConfiguration:choice primaryAction:nil];
            self.baseButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
            [self.baseButton.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
            [self.baseButton addTarget:self action:@selector(chooseBaseTemplate) forControlEvents:UIControlEventTouchUpInside];
            [group addArrangedSubview:self.baseButton];
        }
        id inherited = base[key];
        id value = self.configuration[key];
        BOOL integer = [key isEqualToString:@"memSizeGB"] || [key isEqualToString:@"cpuCores"];
        BOOL scale = [key isEqualToString:@"screenScale"];
        UILabel *name = [UILabel new];
        name.text = label;
        name.numberOfLines = 0;
        name.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
        name.adjustsFontForContentSizeCategory = YES;
        name.isAccessibilityElement = NO;
        UITextField *input = [UITextField new];
        input.delegate = self;
        input.accessibilityLabel = label;
        input.placeholder = inherited ? [NSString stringWithFormat:@"继承 %@", inherited] : field[2];
        input.text = value && (!(integer || scale) || [value doubleValue] > 0)
            ? [NSString stringWithFormat:@"%@", value] : @"";
        input.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        input.adjustsFontForContentSizeCategory = YES;
        input.backgroundColor = MKCardColor();
        input.borderStyle = UITextBorderStyleRoundedRect;
        input.autocorrectionType = UITextAutocorrectionTypeNo;
        input.autocapitalizationType = UITextAutocapitalizationTypeNone;
        input.clearButtonMode = UITextFieldViewModeWhileEditing;
        if (integer) input.keyboardType = UIKeyboardTypeNumberPad;
        if (scale) input.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        [input.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
        self.inputs[key] = input;

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[name, input]];
        row.axis = UILayoutConstraintAxisVertical;
        row.spacing = 5;
        [group addArrangedSubview:row];
    }
    if (templateMode) {
        UIButtonConfiguration *choice = [UIButtonConfiguration tintedButtonConfiguration];
        choice.title = @"运营商";
        choice.image = [UIImage systemImageNamed:@"chevron.up.chevron.down"];
        choice.imagePlacement = NSDirectionalRectEdgeTrailing;
        choice.imagePadding = 8;
        choice.subtitleLineBreakMode = NSLineBreakByWordWrapping;
        self.carrierButton = [UIButton buttonWithConfiguration:choice primaryAction:nil];
        self.carrierButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
        self.carrierButton.showsMenuAsPrimaryAction = YES;
        [self.carrierButton.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
        [self updateCarrierMenu];
        [group addArrangedSubview:self.carrierButton];
    }

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    NSLayoutConstraint *preferredWidth = [content.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32];
    preferredWidth.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
        [scroll.contentLayoutGuide.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],
        [content.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [content.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [content.centerXAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.centerXAnchor],
        [content.widthAnchor constraintLessThanOrEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32],
        [content.widthAnchor constraintLessThanOrEqualToConstant:580],
        preferredWidth,
    ]];
}

- (void)chooseBaseTemplate {
    [self.view endEditing:YES];
    __weak typeof(self) weakSelf = self;
    MKTemplateListController *picker = [[MKTemplateListController alloc]
        initForChoosingBaseWithSelectedKey:self.baseKey onSelect:^BOOL(NSString *key, NSError **error) {
            NSDictionary *prefs = [MKConfig loadRawPreferences];
            NSDictionary *template = [MKConfig templatesByKeyForPreferences:prefs][key];
            if (!template) {
                if (error) *error = [NSError errorWithDomain:@"MorphKit" code:1
                    userInfo:@{NSLocalizedDescriptionKey: @"所选模板已不存在。"}];
                return NO;
            }
            [weakSelf fillFromTemplate:template];
            return YES;
        }];
    [self.navigationController pushViewController:picker animated:YES];
}

- (void)fillFromTemplate:(NSDictionary *)template {
    self.baseKey = template[@"key"];
    UIButtonConfiguration *choice = self.baseButton.configuration;
    NSString *previousTitle = choice.subtitle;
    choice.subtitle = template[@"title"];
    self.baseButton.configuration = choice;
    for (NSArray<NSString *> *field in self.fields) {
        NSString *key = field[0];
        UITextField *input = self.inputs[key];
        if ([key isEqualToString:@"title"] && input.text.length > 0 && ![input.text isEqualToString:previousTitle]) continue;
        id value = template[key];
        input.text = [value isKindOfClass:[NSNumber class]] && [value doubleValue] <= 0
            ? @"" : ([value description] ?: @"");
    }
    self.carrierKey = template[@"carrierKey"];
    [self updateCarrierMenu];
}

- (void)updateCarrierMenu {
    NSMutableArray<UIAction *> *actions = [NSMutableArray array];
    NSString *selection = self.carrierKey ?: @"";
    NSString *selectionTitle = selection;
    __weak typeof(self) weakSelf = self;
    for (NSDictionary *preset in [MKConfig carrierPresets]) {
        NSString *key = preset[@"key"];
        BOOL selected = [selection isEqualToString:key];
        if (selected) selectionTitle = preset[@"title"];
        UIAction *action = [UIAction actionWithTitle:preset[@"title"] image:nil identifier:nil handler:^(__kindof UIAction *action) {
            weakSelf.carrierKey = key;
            [weakSelf updateCarrierMenu];
        }];
        action.state = selected ? UIMenuElementStateOn : UIMenuElementStateOff;
        [actions addObject:action];
    }
    UIButtonConfiguration *choice = self.carrierButton.configuration;
    choice.subtitle = selectionTitle;
    self.carrierButton.configuration = choice;
    self.carrierButton.menu = [UIMenu menuWithChildren:actions];
}

- (UIStackView *)addSectionWithTitle:(NSString *)title toContent:(UIStackView *)content {
    UILabel *heading = [UILabel new];
    heading.text = title;
    heading.numberOfLines = 0;
    heading.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    heading.adjustsFontForContentSizeCategory = YES;
    heading.accessibilityTraits |= UIAccessibilityTraitHeader;

    UIStackView *group = [[UIStackView alloc] initWithArrangedSubviews:@[heading]];
    group.axis = UILayoutConstraintAxisVertical;
    group.spacing = 12;
    group.layoutMarginsRelativeArrangement = YES;
    group.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(15, 14, 16, 14);
    group.backgroundColor = MKCardColor();
    group.layer.cornerRadius = 16;
    [content addArrangedSubview:group];
    return group;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat height = self.formScrollView.bounds.size.height;
    if (height < self.previousViewportHeight) {
        [self revealActiveInputAnimated:NO];
    }
    self.previousViewportHeight = height;
}

- (void)textFieldDidBeginEditing:(UITextField *)textField {
    self.activeInput = textField;
    [self revealActiveInputAnimated:YES];
}

- (void)textFieldDidEndEditing:(UITextField *)textField {
    if (self.activeInput == textField) self.activeInput = nil;
}

- (void)revealActiveInputAnimated:(BOOL)animated {
    UITextField *input = self.activeInput;
    UIScrollView *scroll = self.formScrollView;
    if (!input || scroll.isDragging) return;
    CGRect fieldRect = [input convertRect:input.bounds toView:scroll];
    [scroll scrollRectToVisible:CGRectInset(fieldRect, 0, -10) animated:animated];
}

- (void)saveTapped {
    BOOL templateMode = self.bundleID == nil;
    NSMutableDictionary *updated = [self.configuration mutableCopy] ?: [NSMutableDictionary dictionary];
    for (NSArray<NSString *> *field in self.fields) {
        NSString *key = field[0];
        NSString *text = [self.inputs[key].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (text.length == 0) {
            [updated removeObjectForKey:key];
            continue;
        }
        BOOL numeric = [key isEqualToString:@"memSizeGB"] || [key isEqualToString:@"cpuCores"] || [key isEqualToString:@"screenScale"];
        if (numeric) {
            NSNumber *number = [MKConfig validatedOverrideNumberForKey:key value:text];
            if (!number || number.doubleValue <= 0) {
                [self showSaveError:[NSString stringWithFormat:@"请输入有效的%@，或留空。", field[1]]];
                return;
            }
            updated[key] = number;
        } else {
            updated[key] = text;
        }
    }
    NSError *error = nil;
    BOOL saved;
    if (templateMode) {
        if (![updated[@"title"] length] || ![updated[@"machine"] length]) {
            [self showSaveError:@"请填写模板名称和机型标识。"];
            return;
        }
        if (updated[@"timeZoneID"] && ![NSTimeZone timeZoneWithName:updated[@"timeZoneID"]]) {
            [self showSaveError:@"请输入有效的时区标识，例如 Asia/Shanghai。"];
            return;
        }
        if (!updated[@"deviceName"]) updated[@"deviceName"] = updated[@"title"];
        updated[@"carrierKey"] = self.carrierKey.length > 0 ? self.carrierKey : nil;
        saved = [MKConfig saveCustomTemplate:updated forKey:self.templateKey error:&error];
    } else {
        updated[@"enabled"] = @YES;
        saved = [MKConfig saveAppConfig:updated forBundleID:self.bundleID error:&error];
    }
    if (!saved) {
        [self showSaveError:error.localizedDescription];
        return;
    }
    [self.view endEditing:YES];
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)showSaveError:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"保存失败" message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
