#import "LTCookieTutorialViewController.h"
#import "LTTheme.h"

@interface LTCookieTutorialViewController ()
@property (nonatomic, strong) UITextView *textView;
@end

@implementation LTCookieTutorialViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Cookie Sign-In Guide";
    self.view.backgroundColor = [LTTheme background];

    self.textView = [[UITextView alloc] initWithFrame:self.view.bounds];
    self.textView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.textView.backgroundColor = [LTTheme background];
    self.textView.textColor = [LTTheme text];
    self.textView.font = [UIFont systemFontOfSize:14];
    self.textView.editable = NO;
    self.textView.scrollEnabled = YES;
    self.textView.alwaysBounceVertical = YES;
    // iOS 7+; the armv7 build still runs on iOS 6.
    if ([self.textView respondsToSelector:@selector(setTextContainerInset:)]) {
        self.textView.textContainerInset = UIEdgeInsetsMake(16, 16, 24, 16);
    }
    self.textView.text = [[self class] guideText];
    [self.view addSubview:self.textView];
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation {
    return YES;
}

+ (NSString *)guideText {
    return @"Signing in with cookies\n\n"
            "Re:Cloud uses the same session cookies as the YouTube Music website. You copy them once "
            "from a computer, paste them here, and Re:Cloud stays signed in with that account.\n\n"
            "You need: a computer with Chrome, Edge, Brave, Firefox or Safari, and the Google account "
            "you want to use.\n\n"
            "1. Open music.youtube.com on the computer and sign in. Check that the avatar shows the "
            "account you want.\n\n"
            "2. Open the browser's developer tools:\n"
            "   • Chrome, Edge or Brave: press F12 (Option-Command-I on macOS)\n"
            "   • Firefox: press F12 (Option-Command-I on macOS)\n"
            "   • Safari: Settings → Advanced → Show Develop menu, then press Option-Command-I\n\n"
            "3. Copy the Cookie request header (the most reliable way):\n"
            "   • Open the Network tab and reload the page.\n"
            "   • Click a request to music.youtube.com (look for browse, next or player).\n"
            "   • Under Headers → Request Headers, find \"cookie\".\n"
            "   • Right-click it and choose Copy value. The value starts with SID=… and includes "
            "SAPISID=… or __Secure-3PAPISID=….\n\n"
            "4. Or copy the cookies from the storage panel:\n"
            "   • Chrome, Edge, Brave: Application → Storage → Cookies → https://music.youtube.com\n"
            "   • Firefox: Storage → Cookies → https://music.youtube.com\n"
            "   • Safari: Storage → Cookies\n"
            "   Copy the Name and Value columns. Re:Cloud understands pasted browser rows, but the "
            "Cookie header from step 3 is still the safest.\n\n"
            "5. In Re:Cloud open Settings → Account → Cookies Sign-In, paste into the box and tap "
            "Sign In. The screen closes when YouTube Music returns the account name.\n\n"
            "Pasting only SAPISID\n"
            "If all you have is the SAPISID value, paste that. Re:Cloud will try it, but a full cookie "
            "line (SID and the rest) is much more reliable because YouTube needs the session cookies "
            "as well.\n\n"
            "Keeping it working\n"
            "• Do not use \"Sign out of all devices\" on the Google account: that revokes this cookie.\n"
            "• A cookie normally lasts around two years. When Re:Cloud asks you to sign in again, "
            "repeat these steps for a fresh value.\n"
            "• Treat the cookie like a password: anyone who has it can use the account.\n";
}

@end
