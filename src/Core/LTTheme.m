#import "LTTheme.h"

NSString * const LTThemeModeDidChangeNotification = @"LTThemeModeDidChangeNotification";

@implementation LTTheme

// UIUserInterfaceStyleDark. The enum is not in the SDKs this app compiles with,
// so the value is spelled out and -userInterfaceStyle is called reflectively.
static const NSInteger LTUserInterfaceStyleDark = 2;

static NSString * const kLTThemeMode = @"LTThemeMode";

+ (LTThemeMode)mode {
    NSNumber *saved = [[NSUserDefaults standardUserDefaults] objectForKey:kLTThemeMode];
    if (!saved) return LTThemeModeLight; // light is the default
    NSInteger mode = [saved integerValue];
    if (mode < LTThemeModeSystem || mode > LTThemeModeDark) return LTThemeModeLight;
    return (LTThemeMode)mode;
}

+ (void)setMode:(LTThemeMode)mode {
    if (mode < LTThemeModeSystem) mode = LTThemeModeSystem;
    if (mode > LTThemeModeDark) mode = LTThemeModeDark;
    if (mode == [self mode]) return;
    [[NSUserDefaults standardUserDefaults] setObject:@(mode) forKey:kLTThemeMode];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:LTThemeModeDidChangeNotification object:nil];
}

+ (NSString *)labelForMode:(LTThemeMode)mode {
    switch (mode) {
        case LTThemeModeLight: return @"Light";
        case LTThemeModeDark:  return @"Dark";
        default:               return @"System";
    }
}

+ (BOOL)isDark {
    NSInteger mode = [self mode];
    if (mode == LTThemeModeDark) return YES;
    if (mode == LTThemeModeLight) return NO;
    // System: follow the OS on iOS 13+; light on older devices.
    UITraitCollection *traits = nil;
    UIWindow *window = [[UIApplication sharedApplication] keyWindow];
    if (!window) {
        NSArray *windows = [[UIApplication sharedApplication] windows];
        if (windows.count) window = [windows objectAtIndex:0];
    }
    if ([window respondsToSelector:@selector(traitCollection)]) {
        traits = window.traitCollection;
    }
    if (!traits && [window.rootViewController respondsToSelector:@selector(traitCollection)]) {
        traits = window.rootViewController.traitCollection;
    }
    if (!traits) return NO;

    SEL selector = NSSelectorFromString(@"userInterfaceStyle");
    if (![traits respondsToSelector:selector]) return NO;
    typedef NSInteger (*LTUserInterfaceStyleFunction)(id, SEL);
    LTUserInterfaceStyleFunction function = (LTUserInterfaceStyleFunction)[traits methodForSelector:selector];
    if (!function) return NO;
    return function(traits, selector) == LTUserInterfaceStyleDark;
}

// One palette, two brightness levels. Dark is a true-black page with barely
// raised surfaces and grey-only type; there is no white, red or blue anywhere.
// Light keeps its white surfaces but shares the exact same neutral accent.
static UIColor *LTThemeDarkPage(void) {
    return [UIColor colorWithWhite:0.0f alpha:1.0f];    // #000000
}

static UIColor *LTThemeDarkSurface(void) {
    return [UIColor colorWithWhite:0.045f alpha:1.0f];  // #0B0B0B, rows/cards
}

static UIColor *LTThemeDarkRaised(void) {
    return [UIColor colorWithWhite:0.10f alpha:1.0f];   // #1A1A1A, controls
}

+ (UIColor *)background {
    return [self isDark] ? LTThemeDarkPage() : [UIColor whiteColor];
}

+ (UIColor *)groupedBackground {
    return [self background];
}

+ (UIColor *)cellBackground {
    return [self isDark] ? LTThemeDarkSurface() : [UIColor whiteColor];
}

+ (UIColor *)fill {
    return [self isDark] ? LTThemeDarkRaised()
                         : [UIColor colorWithWhite:0.95f alpha:1.0f];
}

+ (UIColor *)placeholder {
    return [self isDark] ? [UIColor colorWithWhite:0.08f alpha:1.0f]
                         : [UIColor colorWithWhite:0.92f alpha:1.0f];
}

+ (UIColor *)text {
    return [self isDark] ? [UIColor colorWithWhite:0.78f alpha:1.0f]                          // #C7C7C7
                         : [UIColor colorWithRed:0.075f green:0.075f blue:0.075f alpha:1.0f];  // #131313
}

+ (UIColor *)secondaryText {
    return [self isDark] ? [UIColor colorWithWhite:0.52f alpha:1.0f]                          // #858585
                         : [UIColor colorWithWhite:0.24f alpha:0.6f];
}

+ (UIColor *)separator {
    return [self isDark] ? [UIColor colorWithWhite:0.14f alpha:1.0f]                          // #242424
                         : [UIColor colorWithWhite:0.24f alpha:0.29f];
}

+ (UIColor *)accent {
    // A single neutral accent: dark grey on white, light grey on black. The
    // app is monochrome, so selected rows, buttons and glyphs all share it.
    return [self isDark] ? [UIColor colorWithWhite:0.68f alpha:1.0f]                          // #ADADAD
                         : [UIColor colorWithWhite:0.16f alpha:1.0f];                          // #292929
}

+ (UIColor *)tabIcon {
    return [self isDark] ? [UIColor colorWithWhite:0.46f alpha:1.0f]
                         : [UIColor colorWithWhite:0.35f alpha:1.0f];
}

+ (UIColor *)messageBackground {
    // See-through, so the page (or content scrolling underneath) stays faintly
    // visible instead of a flat block sitting on top of it.
    return [self isDark] ? [UIColor colorWithWhite:0.20f alpha:0.55f]
                         : [UIColor colorWithWhite:0.0f alpha:0.055f];
}

+ (UIColor *)messageBorder {
    return [self isDark] ? [UIColor colorWithWhite:1.0f alpha:0.10f]
                         : [UIColor colorWithWhite:0.0f alpha:0.08f];
}

+ (void)styleCell:(UITableViewCell *)cell {
    if (!cell) return;
    cell.backgroundColor = [self cellBackground];
    cell.textLabel.textColor = [self text];
    cell.detailTextLabel.textColor = [self secondaryText];

    // iOS 6 keeps its own opaque white view behind the labels in several cell
    // styles, even after -backgroundColor is set. Clearing it on every theme is
    // harmless in light mode and is what stops a title sitting on a white box
    // in dark mode.
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.textLabel.backgroundColor = [UIColor clearColor];
    cell.detailTextLabel.backgroundColor = [UIColor clearColor];

    if ([self isDark]) {
        // A grouped cell paints a white rounded background view on iOS 6;
        // clearing it is what lets the dark surface through.
        cell.backgroundView = nil;
        UIView *selected = [[UIView alloc] init];
        selected.backgroundColor = [self fill];
        cell.selectedBackgroundView = selected;
    }
}

+ (void)styleTableView:(UITableView *)tableView grouped:(BOOL)grouped {
    if (!tableView) return;
    // On iOS 6 a grouped table still paints its pinstripe/texture background
    // view over -backgroundColor, so clearing it is what actually lets the
    // palette through. iOS 7+ has no such view and ignores the nil.
    tableView.backgroundView = nil;
    tableView.backgroundColor = grouped ? [self groupedBackground] : [self background];
    tableView.separatorColor = [self separator];
    tableView.indicatorStyle = [self isDark] ? UIScrollViewIndicatorStyleWhite
                                             : UIScrollViewIndicatorStyleDefault;
    if ([tableView respondsToSelector:@selector(setSectionIndexColor:)]) {
        tableView.sectionIndexColor = [self secondaryText];
    }
}

+ (void)styleHeaderFooterView:(UIView *)view {
    if (!view) return;
    view.backgroundColor = [UIColor clearColor];
    if (![view isKindOfClass:[UITableViewHeaderFooterView class]]) return;

    UITableViewHeaderFooterView *headerFooter = (UITableViewHeaderFooterView *)view;
    headerFooter.contentView.backgroundColor = [UIColor clearColor];
    headerFooter.textLabel.backgroundColor = [UIColor clearColor];
    headerFooter.textLabel.textColor = [self secondaryText];
    // iOS 6 draws an embossed shadow under grouped header text; on a dark
    // background that reads as a smudge, so remove it.
    headerFooter.textLabel.shadowColor = [UIColor clearColor];
    headerFooter.textLabel.shadowOffset = CGSizeZero;
}

@end
