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

#pragma mark - Dark palette

// Dark is a cool, layered navy: an almost-black page, raised surfaces that step
// up in three visible levels, near-white type and one blue accent. Nothing is
// pure black or pure white, so artwork and hairline borders still read against
// the background on a low-contrast legacy LCD.
static UIColor *LTDarkPage(void)      { return [UIColor colorWithRed:0.039f green:0.047f blue:0.071f alpha:1.0f]; } // #0A0C12
static UIColor *LTDarkRaised(void)    { return [UIColor colorWithRed:0.102f green:0.118f blue:0.157f alpha:1.0f]; } // #1A1E28
static UIColor *LTDarkCard(void)      { return [UIColor colorWithRed:0.063f green:0.075f blue:0.102f alpha:1.0f]; } // #10131A
static UIColor *LTDarkPlaceholder(void){ return [UIColor colorWithRed:0.133f green:0.153f blue:0.212f alpha:1.0f]; } // #222736
static UIColor *LTDarkInk(void)       { return [UIColor colorWithRed:0.949f green:0.965f blue:0.984f alpha:1.0f]; } // #F2F6FB
static UIColor *LTDarkMuted(void)     { return [UIColor colorWithRed:0.612f green:0.651f blue:0.733f alpha:1.0f]; } // #9CA6BB
static UIColor *LTDarkLine(void)      { return [UIColor colorWithRed:0.118f green:0.141f blue:0.188f alpha:1.0f]; } // #1E2430
static UIColor *LTDarkAccent(void)    { return [UIColor colorWithRed:0.431f green:0.659f blue:1.0f alpha:1.0f]; } // #6EA8FF
static UIColor *LTDarkTabs(void)      { return [UIColor colorWithRed:0.420f green:0.463f blue:0.533f alpha:1.0f]; } // #6B7688

+ (UIColor *)background {
    return [self isDark] ? LTDarkPage() : [UIColor whiteColor];
}

+ (UIColor *)groupedBackground {
    return [self background];
}

+ (UIColor *)cellBackground {
    // One step above the page so rows and cards read as raised surfaces.
    return [self isDark] ? LTDarkCard() : [UIColor whiteColor];
}

+ (UIColor *)fill {
    return [self isDark] ? LTDarkRaised()
                         : [UIColor colorWithWhite:0.95f alpha:1.0f];
}

+ (UIColor *)placeholder {
    return [self isDark] ? LTDarkPlaceholder()
                         : [UIColor colorWithWhite:0.92f alpha:1.0f];
}

+ (UIColor *)text {
    return [self isDark] ? LTDarkInk()
                         : [UIColor colorWithRed:0.075f green:0.075f blue:0.075f alpha:1.0f];  // #131313
}

+ (UIColor *)secondaryText {
    return [self isDark] ? LTDarkMuted()
                         : [UIColor colorWithWhite:0.24f alpha:0.6f];
}

+ (UIColor *)separator {
    return [self isDark] ? LTDarkLine()
                         : [UIColor colorWithWhite:0.24f alpha:0.29f];
}

+ (UIColor *)accent {
    // Light keeps the neutral dark-grey action colour; dark gets the blue
    // accent so selected rows, toggles and bar buttons are recognisable.
    return [self isDark] ? LTDarkAccent()
                         : [UIColor colorWithWhite:0.16f alpha:1.0f];                          // #292929
}

+ (UIColor *)tabIcon {
    return [self isDark] ? LTDarkTabs()
                         : [UIColor colorWithWhite:0.35f alpha:1.0f];
}

+ (UIColor *)messageBackground {
    // See-through, so the page (or content scrolling underneath) stays faintly
    // visible instead of a flat block sitting on top of it.
    return [self isDark] ? [UIColor colorWithWhite:1.0f alpha:0.055f]
                         : [UIColor colorWithWhite:0.0f alpha:0.055f];
}

+ (UIColor *)messageBorder {
    return [self isDark] ? [UIColor colorWithWhite:1.0f alpha:0.12f]
                         : [UIColor colorWithWhite:0.0f alpha:0.08f];
}

#pragma mark - Media skin (dark in every theme)

// The player, the queue pane, the popups and the action sheets are a skin of
// their own: they stay dark in light mode too. They use the same navy palette,
// so a theme switch never makes them look like a different app.
+ (UIColor *)playerBackground    { return LTDarkPage(); }
+ (UIColor *)playerElevated      { return LTDarkCard(); }
+ (UIColor *)playerSurface       { return LTDarkRaised(); }
+ (UIColor *)playerPlaceholder   { return LTDarkPlaceholder(); }
+ (UIColor *)playerText          { return LTDarkInk(); }
+ (UIColor *)playerSecondaryText { return LTDarkMuted(); }
+ (UIColor *)playerAccent        { return LTDarkAccent(); }

#pragma mark - Styling helpers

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
