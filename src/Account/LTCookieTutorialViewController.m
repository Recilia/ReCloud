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
    return @"Signing in with a cookie\n\n"
            "Re:Cloud talks to YouTube Music the same way the website does, with the cookies of a "
            "browser that is already signed in. You copy those cookies once, paste them into the app, "
            "and Re:Cloud uses that account from then on.\n\n"
            "You need a computer with a desktop browser and the Google account you want to use. "
            "Phone browsers do not offer developer tools.\n\n"
            "1. On the computer, open music.youtube.com and sign in. Check that the page shows your "
            "account picture and not a \"Sign in\" button.\n\n"
            "2. Open the browser's developer tools:\n"
            "   • Chrome, Edge or Brave: press F12 (Option-Command-I on macOS)\n"
            "   • Firefox: press F12 (Option-Command-I on macOS)\n"
            "   • Safari: enable Settings → Advanced → Show Develop menu, then press Option-Command-I\n\n"
            "3. Open the Network tab and reload music.youtube.com.\n\n"
            "4. Click any request whose Domain is music.youtube.com (a \"browse\" or \"player\" request "
            "works), then open its Headers tab:\n"
            "   • Chrome, Edge or Brave: under Request Headers, right-click the line that starts with "
            "\"cookie:\" and choose Copy value.\n"
            "   • Firefox: under Request Headers, right-click \"Cookie\" and choose Copy value.\n"
            "   • Safari: under Request, select the value of \"Cookie\" and copy it.\n"
            "This copies the whole cookie line in one step. Copying individual rows from the "
            "Application → Cookies panel also works, but is slower.\n\n"
            "5. The copy should be one long line like \"SID=…; HSID=…; SSID=…; APISID=…; SAPISID=…\". "
            "It must contain SID= and SAPISID=. A leading \"Cookie:\" and line breaks are harmless.\n\n"
            "6. In Re:Cloud open Settings → Account → Cookies Sign-In, paste that line into the box "
            "and tap Sign In. The app checks the cookie with YouTube Music first, so a bad paste "
            "never replaces a sign-in that already works.\n\n"
            "If it says no account came back\n"
            "• Copy a fresh line from a request made after the page finished loading.\n"
            "• Check that the browser is still signed in. Signing out, or \"Sign out of all "
            "devices\", invalidates the cookie.\n"
            "• Use the Google account you actually want Re:Cloud to use.\n\n"
            "Keeping it working\n"
            "• Do not use \"Sign out of all devices\" on the Google account: that revokes this cookie.\n"
            "• Google rotates its short-lived session cookies. If Re:Cloud later asks you to sign in "
            "again, repeat these steps for a fresh line.\n"
            "• Treat the cookie like a password: anyone who has it can use the account. It is stored "
            "only on this device.\n";
}

@end
