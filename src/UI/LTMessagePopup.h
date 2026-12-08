#import <UIKit/UIKit.h>

// A small translucent message card shown over the whole window. It replaces
// opaque UIAlertView boxes for app-owned messages (sign-in errors, etc.) so
// the page stays faintly visible behind the panel. Tap outside or OK to close.
@interface LTMessagePopup : UIView

+ (void)showInView:(UIView *)view title:(NSString *)title body:(NSString *)body;
+ (void)dismissCurrent;

@end
