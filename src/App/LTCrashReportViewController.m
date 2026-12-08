#import "LTCrashReportViewController.h"
#import "LTCrashReporter.h"
#import "LTTheme.h"

@interface LTCrashReportViewController () <UIAlertViewDelegate>
@property (nonatomic, copy) NSString *report;
@property (nonatomic, strong) UITextView *textView;
@end

@implementation LTCrashReportViewController

- (instancetype)initWithReport:(NSString *)report {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _report = [report copy];
        self.title = @"Startup report";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [LTTheme background];

    CGRect bounds = self.view.bounds;
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16, 16, width - 32, 44)];
    title.backgroundColor = [UIColor clearColor];
    title.font = [UIFont boldSystemFontOfSize:17];
    title.textColor = [LTTheme text];
    title.numberOfLines = 2;
    title.text = @"Re:Cloud did not finish starting last time";
    [self.view addSubview:title];

    CGFloat textTop = 68;
    CGFloat buttonHeight = 40;
    UITextView *textView = [[UITextView alloc] initWithFrame:CGRectMake(12, textTop,
                                                                       width - 24,
                                                                       height - textTop - buttonHeight - 24)];
    textView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    textView.editable = NO;
    textView.font = [UIFont systemFontOfSize:11];
    textView.textColor = [LTTheme text];
    textView.backgroundColor = [LTTheme fill];
    textView.text = self.report ?: @"(no report text)";
    [self.view addSubview:textView];
    self.textView = textView;

    CGFloat buttonTop = height - buttonHeight - 12;
    UIButton *copy = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    copy.frame = CGRectMake(16, buttonTop, (width - 48) / 2.0f, buttonHeight);
    copy.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleRightMargin;
    [copy setTitle:@"Copy report" forState:UIControlStateNormal];
    // -tintColor is iOS 7+; sending the setter on iOS 6 would abort.
    if ([copy respondsToSelector:@selector(setTintColor:)]) {
        copy.tintColor = [LTTheme accent];
    }
    [copy addTarget:self action:@selector(copyTapped:) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:copy];

    UIButton *proceed = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    proceed.frame = CGRectMake(width / 2.0f + 8, buttonTop, (width - 48) / 2.0f, buttonHeight);
    proceed.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleLeftMargin;
    [proceed setTitle:@"Continue" forState:UIControlStateNormal];
    if ([proceed respondsToSelector:@selector(setTintColor:)]) {
        proceed.tintColor = [LTTheme accent];
    }
    [proceed addTarget:self action:@selector(continueTapped:) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:proceed];
}

- (void)copyTapped:(id)sender {
    [[UIPasteboard generalPasteboard] setString:self.report ?: @""];
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Copied"
                                                    message:@"The report is on the clipboard."
                                                   delegate:nil
                                          cancelButtonTitle:@"OK"
                                          otherButtonTitles:nil];
    [alert show];
}

- (void)continueTapped:(id)sender {
    void (^block)(void) = self.onContinue;
    if (block) block();
}

@end
