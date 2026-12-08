#import "LTMessagePopup.h"
#import "LTTheme.h"
#import "LTTransitionSettings.h"

static LTMessagePopup *sCurrentPopup = nil;

@interface LTMessagePopup ()
@property (nonatomic, strong) UIView *dimView;
@property (nonatomic, strong) UIView *panel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIScrollView *bodyScroll;
@property (nonatomic, strong) UILabel *bodyLabel;
@property (nonatomic, strong) UIButton *okButton;
@property (nonatomic, copy) NSString *titleText;
@property (nonatomic, copy) NSString *bodyText;
@end

@implementation LTMessagePopup

+ (void)showInView:(UIView *)view title:(NSString *)title body:(NSString *)body {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showInView:view title:title body:body];
        });
        return;
    }

    [self dismissCurrent];

    UIWindow *window = view.window;
    if (!window) window = [[UIApplication sharedApplication] keyWindow];
    if (!window) {
        id delegate = [[UIApplication sharedApplication] delegate];
        if ([delegate respondsToSelector:@selector(window)]) window = [delegate window];
    }
    if (!window) return;

    LTMessagePopup *popup = [[LTMessagePopup alloc] initWithFrame:window.bounds];
    popup.titleText = title;
    popup.bodyText = body;
    popup.titleLabel.text = title;
    popup.bodyLabel.text = body;
    popup.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [popup setNeedsLayout];
    [window addSubview:popup];
    sCurrentPopup = popup;

    popup.alpha = 0.0f;
    [LTTransitionSettings animateWithDuration:0.18f animations:^{
        popup.alpha = 1.0f;
    }];
}

+ (void)dismissCurrent {
    if (!sCurrentPopup) return;
    LTMessagePopup *popup = sCurrentPopup;
    sCurrentPopup = nil;
    [popup dismiss];
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        BOOL dark = [LTTheme isDark];

        self.backgroundColor = [UIColor clearColor];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        self.dimView = [[UIView alloc] initWithFrame:self.bounds];
        self.dimView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.dimView.backgroundColor = [UIColor colorWithWhite:0.0f alpha:dark ? 0.55f : 0.25f];
        [self addSubview:self.dimView];

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                             action:@selector(backgroundTapped:)];
        [self.dimView addGestureRecognizer:tap];

        self.panel = [[UIView alloc] init];
        // Translucent, not a flat alert block: the page stays visible through it.
        self.panel.backgroundColor = dark ? [[LTTheme playerSurface] colorWithAlphaComponent:0.97f]
                                          : [UIColor colorWithWhite:0.99f alpha:0.90f];
        self.panel.layer.cornerRadius = 14.0f;
        self.panel.layer.borderWidth = 1.0f / [UIScreen mainScreen].scale;
        self.panel.layer.borderColor = [LTTheme messageBorder].CGColor;
        self.panel.layer.shadowColor = [UIColor blackColor].CGColor;
        self.panel.layer.shadowOpacity = dark ? 0.55f : 0.18f;
        self.panel.layer.shadowRadius = 18.0f;
        self.panel.layer.shadowOffset = CGSizeMake(0.0f, 8.0f);
        [self addSubview:self.panel];

        self.titleLabel = [[UILabel alloc] init];
        self.titleLabel.font = [UIFont boldSystemFontOfSize:16];
        self.titleLabel.textColor = [LTTheme text];
        self.titleLabel.textAlignment = NSTextAlignmentCenter;
        self.titleLabel.numberOfLines = 1;
        self.titleLabel.backgroundColor = [UIColor clearColor];
        [self.panel addSubview:self.titleLabel];

        self.bodyScroll = [[UIScrollView alloc] init];
        self.bodyScroll.backgroundColor = [UIColor clearColor];
        self.bodyScroll.showsVerticalScrollIndicator = YES;
        [self.panel addSubview:self.bodyScroll];

        self.bodyLabel = [[UILabel alloc] init];
        self.bodyLabel.font = [UIFont systemFontOfSize:14];
        self.bodyLabel.textColor = [LTTheme text];
        self.bodyLabel.numberOfLines = 0;
        self.bodyLabel.backgroundColor = [UIColor clearColor];
        [self.bodyScroll addSubview:self.bodyLabel];

        self.okButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.okButton.backgroundColor = dark ? [LTTheme playerAccent] : [LTTheme accent];
        [self.okButton setTitleColor:dark ? [UIColor colorWithWhite:0.05f alpha:1.0f] : [UIColor whiteColor]
                            forState:UIControlStateNormal];
        self.okButton.titleLabel.font = [UIFont boldSystemFontOfSize:15];
        self.okButton.layer.cornerRadius = 8.0f;
        [self.okButton setTitle:@"OK" forState:UIControlStateNormal];
        [self.okButton addTarget:self action:@selector(okTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.panel addSubview:self.okButton];

        self.titleLabel.text = self.titleText;
        self.bodyLabel.text = self.bodyText;
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.dimView.frame = self.bounds;

    CGFloat screenW = self.bounds.size.width;
    CGFloat screenH = self.bounds.size.height;
    CGFloat pad = 18.0f;
    CGFloat panelW = MIN(screenW - 48.0f, 340.0f);
    CGFloat contentW = panelW - pad * 2.0f;
    if (contentW < 80.0f) return;

    CGFloat titleH = self.titleText.length ? 22.0f : 0.0f;
    CGFloat titleGap = self.titleText.length ? 8.0f : 0.0f;
    CGFloat buttonH = 40.0f;
    CGFloat buttonGap = 14.0f;

    CGSize bodyFit = [self.bodyText sizeWithFont:[UIFont systemFontOfSize:14]
                              constrainedToSize:CGSizeMake(contentW, CGFLOAT_MAX)
                                  lineBreakMode:NSLineBreakByWordWrapping];
    CGFloat maxPanelH = screenH - 64.0f;
    CGFloat maxBodyH = maxPanelH - (pad * 2.0f + titleH + titleGap + buttonGap + buttonH);
    if (maxBodyH < 40.0f) maxBodyH = 40.0f;
    CGFloat bodyH = MIN(MAX(bodyFit.height, 20.0f), maxBodyH);

    CGFloat panelH = pad + titleH + titleGap + bodyH + buttonGap + buttonH + pad;
    self.panel.frame = CGRectMake(floorf((screenW - panelW) / 2.0f),
                                  floorf((screenH - panelH) / 2.0f),
                                  panelW, panelH);

    CGFloat y = pad;
    self.titleLabel.frame = CGRectMake(pad, y, contentW, titleH);
    y += titleH + titleGap;

    self.bodyScroll.frame = CGRectMake(pad, y, contentW, bodyH);
    self.bodyScroll.contentSize = CGSizeMake(contentW, MAX(bodyFit.height, bodyH));
    self.bodyScroll.scrollEnabled = (bodyFit.height > bodyH + 0.5f);
    self.bodyLabel.frame = CGRectMake(0.0f, 0.0f, contentW, MAX(bodyFit.height, 20.0f));

    self.okButton.frame = CGRectMake(pad, panelH - pad - buttonH, contentW, buttonH);
}

- (void)backgroundTapped:(id)sender {
    [self dismiss];
}

- (void)okTapped:(id)sender {
    [self dismiss];
}

- (void)dismiss {
    if (sCurrentPopup == self) sCurrentPopup = nil;
    __weak LTMessagePopup *weakSelf = self;
    [LTTransitionSettings animateWithDuration:0.16f animations:^{
        weakSelf.alpha = 0.0f;
    } completion:^(BOOL finished) {
        [weakSelf removeFromSuperview];
    }];
}

@end
