// SPDX-License-Identifier: GPL-3.0-or-later

#import "MKStatusController.h"
#import "MKAppearance.h"
#import "MKConfig.h"

@interface MKStatusController ()
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *appsButton;
@property (nonatomic, strong) UIButton *templatesButton;
@property (nonatomic, strong) UIStackView *metrics;
@end

@implementation MKStatusController

- (UILabel *)labelWithText:(NSString *)text style:(UIFontTextStyle)style color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.text = text;
    label.font = [UIFont preferredFontForTextStyle:style];
    label.adjustsFontForContentSizeCategory = YES;
    label.textColor = color;
    label.numberOfLines = 0;
    return label;
}

- (UIButton *)cardWithTitle:(NSString *)title symbol:(NSString *)symbol color:(UIColor *)color fill:(UIColor *)fill action:(SEL)action {
    UIButtonConfiguration *config = [UIButtonConfiguration tintedButtonConfiguration];
    config.title = @"—";
    config.subtitle = title;
    config.image = [UIImage systemImageNamed:symbol];
    config.imagePlacement = NSDirectionalRectEdgeTop;
    config.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithTextStyle:UIFontTextStyleTitle2];
    config.imagePadding = 19;
    config.titlePadding = 6;
    config.titleAlignment = UIButtonConfigurationTitleAlignmentLeading;
    config.subtitleLineBreakMode = NSLineBreakByWordWrapping;
    config.contentInsets = NSDirectionalEdgeInsetsMake(22, 18, 22, 18);
    config.baseForegroundColor = color;
    config.cornerStyle = UIButtonConfigurationCornerStyleFixed;
    config.background.backgroundColor = fill;
    config.background.cornerRadius = 20;
    config.background.strokeColor = MKColor(0xd6dfe9, 0x2c3544);
    config.background.strokeWidth = 1;
    config.titleTextAttributesTransformer = ^NSDictionary *(NSDictionary *attributes) {
        NSMutableDictionary *result = [attributes mutableCopy];
        result[NSFontAttributeName] = [UIFont preferredFontForTextStyle:UIFontTextStyleTitle1];
        return result;
    };
    config.subtitleTextAttributesTransformer = ^NSDictionary *(NSDictionary *attributes) {
        NSMutableDictionary *result = [attributes mutableCopy];
        result[NSFontAttributeName] = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
        return result;
    };
    UIButton *button = [UIButton buttonWithConfiguration:config primaryAction:nil];
    button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = MKSurfaceColor();

    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];

    NSString *version = [[NSBundle bundleForClass:self.class] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    UIColor *heroInk = MKColor(0x0d2c59, 0xd8e6fa);
    UILabel *name = [self labelWithText:@"MorphKit" style:UIFontTextStyleLargeTitle color:heroInk];
    name.accessibilityTraits |= UIAccessibilityTraitHeader;
    UILabel *platform = [self labelWithText:version.length ? [NSString stringWithFormat:@"iOS Rootless · v%@", version] : @"iOS Rootless"
                                        style:UIFontTextStyleSubheadline color:heroInk];
    self.statusLabel = [self labelWithText:nil style:UIFontTextStyleBody color:heroInk];

    UIStackView *hero = [[UIStackView alloc] initWithArrangedSubviews:@[name, platform, self.statusLabel]];
    hero.axis = UILayoutConstraintAxisVertical;
    hero.spacing = 4;
    [hero setCustomSpacing:24 afterView:platform];
    hero.layoutMarginsRelativeArrangement = YES;
    hero.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(27, 22, 27, 22);
    hero.backgroundColor = MKColor(0xd8e6fa, 0x1d3c68);
    hero.layer.cornerRadius = 22;

    self.appsButton = [self cardWithTitle:@"已启用的应用规则" symbol:@"iphone" color:MKColor(0x0b392c, 0xc0f0e1)
                                     fill:MKColor(0xd2efe5, 0x163e33) action:@selector(appsTapped)];
    self.templatesButton = [self cardWithTitle:@"机型模板" symbol:@"doc.text.fill" color:heroInk
                                          fill:MKColor(0xe3ecf5, 0x243347) action:@selector(templatesTapped)];
    self.metrics = [[UIStackView alloc] initWithArrangedSubviews:@[self.appsButton, self.templatesButton]];
    self.metrics.spacing = 12;
    self.metrics.distribution = UIStackViewDistributionFillEqually;
    [self updateMetricLayout];

    UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:@[hero, self.metrics]];
    content.axis = UILayoutConstraintAxisVertical;
    content.spacing = 17;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:content];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    NSLayoutConstraint *preferredWidth = [content.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32];
    preferredWidth.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [content.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
        [content.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-20],
        [content.centerXAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.centerXAnchor],
        [content.widthAnchor constraintLessThanOrEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32],
        [content.widthAnchor constraintLessThanOrEqualToConstant:580],
        preferredWidth,
    ]];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    NSDictionary *prefs = [MKConfig loadRawPreferences];
    NSDictionary *apps = prefs[@"apps"];
    NSUInteger enabledCount = 0;
    for (NSDictionary *app in apps.allValues) {
        if ([app[@"enabled"] boolValue]) enabledCount++;
    }
    self.statusLabel.text = [prefs[@"enabled"] boolValue] ? @"MorphKit 已启用" : @"MorphKit 已停用";
    [self setCount:enabledCount forButton:self.appsButton];
    [self setCount:[MKConfig templatesByKeyForPreferences:prefs].count forButton:self.templatesButton];
}

- (void)setCount:(NSUInteger)count forButton:(UIButton *)button {
    UIButtonConfiguration *configuration = button.configuration;
    configuration.title = [NSString stringWithFormat:@"%lu", (unsigned long)count];
    button.configuration = configuration;
    button.accessibilityLabel = [NSString stringWithFormat:@"%@，%@", configuration.subtitle, configuration.title];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self updateMetricLayout];
}

- (void)updateMetricLayout {
    self.metrics.axis = UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory)
        ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
}

- (void)appsTapped {
    if (self.openApps) self.openApps();
}

- (void)templatesTapped {
    if (self.openTemplates) self.openTemplates();
}

@end
