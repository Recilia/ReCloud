#import <UIKit/UIKit.h>

// Full-screen report shown on the launch after a crash. It exists so an iOS 6
// device can report why it died without Xcode, syslog or a file-transfer tool.
@interface LTCrashReportViewController : UIViewController

@property (nonatomic, copy) void (^onContinue)(void);

- (instancetype)initWithReport:(NSString *)report;

@end
