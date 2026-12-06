#import <UIKit/UIKit.h>
#import "LTAppDelegate.h"
#import "LTCrashReporter.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        // Install signal/exception capture before UIKit starts, so a fault
        // during framework initialisation is still written to Documents.
        LTCrashReporterInstall();
        LTCrashReporterBreadcrumb(@"main() entered, calling UIApplicationMain");
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([LTAppDelegate class]));
    }
}
