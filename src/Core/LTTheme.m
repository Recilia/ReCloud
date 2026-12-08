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

// Dark is black with very dark grey raised surfaces. Nothing in dark mode is
// pure white: text tops out at light grey and every control is grey. Light
// keeps its white surfaces but shares the same neutral, red-free accent.
static UIColor *LTThemeDarkSurface(void) {
    return [UIColor colorWithWhite:0.0f alpha:1.0f]; // #000000, black page
}

static UIColor *LTThemeDarkRaised(void) {
    return [UIColor colorWithWhite:0.10f alpha:1.0f]; // #1A1A1A, controls
}

+ (UIColor *)background {
    return [self isDark] ? LTThemeDarkSurface() : [UIColor whiteColor];
}

+ (UIColor *)groupedBackground {
    return [self background];
}

+ (UIColor *)cellBackground {
    // Barely above the black page so rows/cards still read as surfaces.
    return [self isDark] ? [UIColor colorWithWhite:0.045f alpha:1.0f]  // #0B0B0B
                         : [UIColor whiteColor];
}

+ (UIColor *)fill {
    return [self isDark] ? LTThemeDarkRaised()
                         : [UIColor colorWithWhite:0.95f alpha:1.0f];
}

+ (UIColor *)placeholder {
    return [self isDark] ? LTThemeDarkRaised()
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
    // Neutral in both themes: light uses a dark grey action colour (no red),
    // dark uses grey; the app has one uniform monochrome accent.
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
    if ([self isDark]) {
        // iOS 6 grouped cells paint their own white rounded background view
        // over -backgroundColor. Clearing it is what actually lets the dark
        // surface through; on iOS 7+ it is nil already. Light mode keeps the
        // stock grouped-cell look.
        cell.backgroundView = nil;
        cell.contentView.backgroundColor = [UIColor clearColor];
        cell.textLabel.backgroundColor = [UIColor clearColor];
        cell.detailTextLabel.backgroundColor = [UIColor clearColor];
        UIView *selected = [[UIView alloc] init];
        selected.backgroundColor = [self fill];
        cell.selectedBackgroundView = selected;
    }
}

+ (void)styleTableView:(UITableView *)tableView grouped:(BOOL)grouped {
    if (!tableView) return;
    // On iOS 6 a grouped table still paints its pinstripe/texture background
    // view over -backgroundColor, so clearing it is what actually lets the
    // dark palette through. iOS 7+ has no such view and ignores the nil.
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
