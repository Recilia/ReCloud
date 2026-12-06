#import <Foundation/Foundation.h>

// On-device crash diagnostics for builds that cannot be debugged with Xcode
// (iOS 6 devices, IPA installs with no syslog). Everything is written into the
// app's Documents directory, which is visible through iTunes file sharing
// (UIFileSharingEnabled is set in Info.plist), so a fault can be read without
// pulling a log off the device.
//
// Install once at the very top of main(), before UIApplicationMain, so faults
// raised while UIKit initialises are captured too.

void LTCrashReporterInstall(void);

// Appends a timestamped line to Documents/lt_launch.log. Call it at each step
// of launch; the last line written before a crash identifies the failing step.
void LTCrashReporterBreadcrumb(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);

// Returns a human-readable report when the previous launch did not finish,
// otherwise nil. Read it before building the normal UI.
NSString *LTCrashReporterPendingReport(void);

// Deletes the crash file and starts a fresh launch log.
void LTCrashReporterClear(void);

// Appends the "LAUNCH COMPLETE" marker that tells the next launch this one was
// healthy. Call it once the root UI is on screen.
void LTCrashReporterMarkLaunchComplete(void);

// Writes an exception report to Documents/lt_crash.txt. Safe to call from an
// @catch block.
void LTCrashReporterRecordException(NSException *exception);
