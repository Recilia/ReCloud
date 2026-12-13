#import <UIKit/UIKit.h>

// Central place for the colors the app needs to change between light and
// dark appearance, plus the user-selectable theme mode (Settings → Theme).
//
// A manual override stored in NSUserDefaults works on every iOS version;
// "System" follows the OS on iOS 13+ and is light on older devices. NEW
// INSTALLS DEFAULT TO LIGHT; dark is a black/grey monochrome skin with the
// same neutral accent, so switching modes never introduces a second palette.
// Changing the mode posts LTThemeModeDidChangeNotification so the app delegate
// can rebuild the UI with the new palette.
//
// The app ships against old SDKs (iOS 9.3 / 11.4), so it cannot use the iOS 13
// dynamic system colors: the matching plain color is returned per call.
typedef NS_ENUM(NSInteger, LTThemeMode) {
    LTThemeModeSystem = 0,
    LTThemeModeLight  = 1,
    LTThemeModeDark   = 2,
};

extern NSString * const LTThemeModeDidChangeNotification;

@interface LTTheme : NSObject

+ (LTThemeMode)mode;
+ (void)setMode:(LTThemeMode)mode;   // persists and posts the change notification
+ (NSString *)labelForMode:(LTThemeMode)mode;

// Resolves the stored mode: Dark/Light are fixed; System follows the OS on
// iOS 13+ and is light on older devices. Light is the default when the user
// has never picked a mode.
+ (BOOL)isDark;

+ (UIColor *)background;         // page / table background
+ (UIColor *)groupedBackground;  // behind grouped (settings-style) content
+ (UIColor *)cellBackground;     // raised surface inside grouped content
+ (UIColor *)fill;               // subtle fills (buttons, chips)
+ (UIColor *)placeholder;        // artwork placeholders
+ (UIColor *)text;               // primary text
+ (UIColor *)secondaryText;      // captions, detail text
+ (UIColor *)separator;
+ (UIColor *)accent;             // one neutral accent for both themes (no red/blue)
+ (UIColor *)tabIcon;            // unselected tab bar icons

// Semi-transparent message panels (empty states, dialogs). Both return a
// see-through fill plus a faint hairline border so a message never reads as
// an opaque white/grey block over the page.
+ (UIColor *)messageBackground;
+ (UIColor *)messageBorder;

// Applies the active palette to a standard table cell: background, label text
// colors, and clear label/content backgrounds. Without the clear backgrounds
// iOS 6 keeps its own white view behind the title even though the cell itself
// was recolored, which is what made song titles sit on white rectangles.
+ (void)styleCell:(UITableViewCell *)cell;

// Same for a table view: background, separator tint, scroll indicators and
// the section index. Clears the iOS 6 pinstripe background view.
+ (void)styleTableView:(UITableView *)tableView grouped:(BOOL)grouped;

// Clears the iOS 6 header/footer background and applies muted text.
+ (void)styleHeaderFooterView:(UIView *)view;

@end
