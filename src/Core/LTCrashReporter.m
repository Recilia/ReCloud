#import "LTCrashReporter.h"
#import <signal.h>
#import <fcntl.h>
#import <unistd.h>
#import <string.h>
#import <limits.h>
#import <time.h>

#ifndef PATH_MAX
#define PATH_MAX 1024
#endif

// Cached C strings so the signal handler never touches Foundation.
static char gCrashPath[PATH_MAX];
static char gLogPath[PATH_MAX];
static BOOL gInstalled = NO;
static BOOL gHasPending = NO;
static NSString *gPreviousCrash = nil;
static NSString *gPreviousLog = nil;

static BOOL LTCRDirectoryIsWritable(NSString *path) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *probe = [path stringByAppendingPathComponent:@".lt_crash_probe"];
    if ([fm createFileAtPath:probe contents:[NSData data] attributes:nil]) {
        [fm removeItemAtPath:probe error:NULL];
        return YES;
    }
    return NO;
}

// Where the crash/log files go. Documents is the right place for a sandboxed
// install, but a /Applications install on iOS 6 has no container: the directory
// does not exist, creating it under the (root-owned) app bundle fails, and every
// write below then failed silently. That is why an iOS 6 launch fault produced
// no lt_crash.txt and never showed the report screen. Fall back to the legacy
// jailbreak location LTDataDirectory also uses, then to /tmp, so a fault is
// always recorded somewhere reachable from Filza/iFile.
static NSString *LTCRLogDirectory(void) {
    static NSString *dir;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        NSMutableArray *candidates = [NSMutableArray array];
        NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        if (paths.count) [candidates addObject:[paths objectAtIndex:0]];
        [candidates addObject:@"/var/mobile/Documents/LegacyMusic"];
        [candidates addObject:@"/tmp"];
        for (NSString *candidate in candidates) {
            [fm createDirectoryAtPath:candidate withIntermediateDirectories:YES attributes:nil error:NULL];
            if (LTCRDirectoryIsWritable(candidate)) {
                dir = candidate;
                break;
            }
        }
        if (!dir.length) dir = NSTemporaryDirectory();
        if (!dir.length) dir = @"/tmp";
    });
    return dir;
}

static void LTCRCopyPath(const char *source, char *destination) {
    if (!source) {
        destination[0] = '\0';
        return;
    }
    size_t length = strlen(source);
    if (length >= PATH_MAX) length = PATH_MAX - 1;
    memcpy(destination, source, length);
    destination[length] = '\0';
}

static NSString *LTCRStringFromFile(NSString *path) {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data.length) return nil;
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!text) text = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    return text;
}

// Opens, writes and closes without any Objective-C, so it is safe to call from
// a signal handler as well as normal code. O_APPEND keeps concurrent writers
// from interleaving mid-line on the platforms we support.
static void LTCRWriteCString(const char *path, const char *text, BOOL truncate) {
    if (!path || !path[0] || !text) return;
    int flags = O_WRONLY | O_CREAT | (truncate ? O_TRUNC : O_APPEND);
    int fd = open(path, flags, 0644);
    if (fd < 0) return;
    size_t length = strlen(text);
    size_t written = 0;
    while (written < length) {
        ssize_t n = write(fd, text + written, length - written);
        if (n <= 0) break;
        written += (size_t)n;
    }
    close(fd);
}

static int LTCRAppendUInt(char *destination, unsigned int value) {
    char digits[16];
    int count = 0;
    if (value == 0) {
        destination[0] = '0';
        return 1;
    }
    while (value > 0 && count < (int)sizeof(digits)) {
        digits[count++] = (char)('0' + (value % 10));
        value /= 10;
    }
    for (int i = 0; i < count; i++) destination[i] = digits[count - 1 - i];
    return count;
}

static void LTCRSignalHandler(int sig) {
    const char *name = "SIGNAL";
    switch (sig) {
        case SIGSEGV: name = "SIGSEGV"; break;
        case SIGBUS:  name = "SIGBUS";  break;
        case SIGABRT: name = "SIGABRT"; break;
        case SIGILL:  name = "SIGILL";  break;
        case SIGFPE:  name = "SIGFPE";  break;
        case SIGTRAP: name = "SIGTRAP"; break;
        default: break;
    }

    char buffer[96];
    int offset = 0;
    const char *prefix = "CRASH SIGNAL ";
    while (*prefix) buffer[offset++] = *prefix++;
    while (*name) buffer[offset++] = *name++;
    buffer[offset++] = ' ';
    buffer[offset++] = '(';
    offset += LTCRAppendUInt(buffer + offset, (unsigned int)sig);
    buffer[offset++] = ')';
    buffer[offset++] = '\n';
    buffer[offset] = '\0';

    LTCRWriteCString(gCrashPath, buffer, YES);
    LTCRWriteCString(gLogPath, buffer, NO);

    // Restore the default action and re-raise so the system still records the
    // termination instead of looping on the faulting instruction.
    signal(sig, SIG_DFL);
    raise(sig);
}

static void LTCRRecordException(NSException *exception) {
    @try {
        NSString *text = [NSString stringWithFormat:
                          @"UNCAUGHT EXCEPTION\nNAME: %@\nREASON: %@\nCALL STACK:\n%@\n",
                          exception.name ?: @"(null)",
                          exception.reason ?: @"(null)",
                          exception.callStackSymbols ?: @[]];
        NSString *path = [NSString stringWithUTF8String:gCrashPath];
        [text writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL];

        NSString *line = [NSString stringWithFormat:@"[%@] UNCAUGHT EXCEPTION %@: %@\n",
                          [NSDate date], exception.name ?: @"(null)", exception.reason ?: @"(null)"];
        LTCRWriteCString(gLogPath, [line UTF8String], NO);
    } @catch (__unused NSException *inner) {
        // Nothing useful can be done if even the report cannot be written.
    }
}

static void LTCRExceptionHandler(NSException *exception) {
    LTCRRecordException(exception);
}

void LTCrashReporterRecordException(NSException *exception) {
    if (!gInstalled) LTCrashReporterInstall();
    LTCRRecordException(exception);
}

static NSString *LTCRLogHeader(void) {
    NSString *version = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    if (!version.length) version = @"?";
    return [NSString stringWithFormat:@"=== Re:Cloud launch log ===\nversion: %@\n", version];
}

void LTCrashReporterInstall(void) {
    if (gInstalled) return;
    gInstalled = YES;

    NSString *directory = LTCRLogDirectory();
    LTCRCopyPath([[directory stringByAppendingPathComponent:@"lt_crash.txt"] UTF8String], gCrashPath);
    LTCRCopyPath([[directory stringByAppendingPathComponent:@"lt_launch.log"] UTF8String], gLogPath);

    NSString *crashPath = [NSString stringWithUTF8String:gCrashPath];
    NSString *logPath = [NSString stringWithUTF8String:gLogPath];

    // Inspect the previous launch before this launch's log replaces it.
    gPreviousCrash = LTCRStringFromFile(crashPath);
    gPreviousLog = LTCRStringFromFile(logPath);
    BOOL hadLog = (gPreviousLog.length > 0);
    BOOL completed = hadLog && [gPreviousLog rangeOfString:@"LAUNCH COMPLETE"].location != NSNotFound;
    gHasPending = (gPreviousCrash.length > 0) || (hadLog && !completed);

    LTCRWriteCString(gLogPath, [LTCRLogHeader() UTF8String], YES);

    // A dedicated stack lets the SIGSEGV handler run even when the faulting
    // thread has exhausted its own stack.
    static char alternateStack[64 * 1024];
    stack_t stack;
    memset(&stack, 0, sizeof(stack));
    stack.ss_sp = alternateStack;
    stack.ss_size = sizeof(alternateStack);
    stack.ss_flags = 0;
    sigaltstack(&stack, NULL);

    struct sigaction action;
    memset(&action, 0, sizeof(action));
    action.sa_handler = LTCRSignalHandler;
    sigemptyset(&action.sa_mask);
    action.sa_flags = SA_ONSTACK | SA_RESETHAND;

    sigaction(SIGSEGV, &action, NULL);
    sigaction(SIGBUS, &action, NULL);
    sigaction(SIGABRT, &action, NULL);
    sigaction(SIGILL, &action, NULL);
    sigaction(SIGFPE, &action, NULL);
    sigaction(SIGTRAP, &action, NULL);

    NSSetUncaughtExceptionHandler(&LTCRExceptionHandler);
}

void LTCrashReporterBreadcrumb(NSString *format, ...) {
    if (!format) return;
    if (!gInstalled) LTCrashReporterInstall();

    va_list arguments;
    va_start(arguments, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:arguments];
    va_end(arguments);

    NSString *line = [NSString stringWithFormat:@"[%@] %@\n", [NSDate date], message];
    LTCRWriteCString(gLogPath, [line UTF8String], NO);
}

NSString *LTCrashReporterPendingReport(void) {
    if (!gInstalled) LTCrashReporterInstall();
    if (!gHasPending) return nil;

    NSMutableString *report = [NSMutableString string];
    [report appendString:@"Re:Cloud detected that the previous launch did not finish.\n"];
    [report appendString:@"This report is also saved as Documents/lt_crash.txt.\n\n"];

    if (gPreviousCrash.length) {
        [report appendString:@"--- Crash ---\n"];
        [report appendString:gPreviousCrash];
        if (![gPreviousCrash hasSuffix:@"\n"]) [report appendString:@"\n"];
        [report appendString:@"\n"];
    }

    if (gPreviousLog.length) {
        [report appendString:@"--- Launch log ---\n"];
        // Only the tail matters; the head is just the banner.
        NSUInteger length = gPreviousLog.length;
        NSUInteger start = length > 6000 ? length - 6000 : 0;
        [report appendString:[gPreviousLog substringFromIndex:start]];
        if (![gPreviousLog hasSuffix:@"\n"]) [report appendString:@"\n"];
    }
    return report;
}

void LTCrashReporterClear(void) {
    if (!gInstalled) LTCrashReporterInstall();
    NSFileManager *manager = [NSFileManager defaultManager];
    [manager removeItemAtPath:[NSString stringWithUTF8String:gCrashPath] error:NULL];
    [manager removeItemAtPath:[NSString stringWithUTF8String:gLogPath] error:NULL];
    gPreviousCrash = nil;
    gPreviousLog = nil;
    gHasPending = NO;
    LTCRWriteCString(gLogPath, [LTCRLogHeader() UTF8String], YES);
}

NSString *LTCrashReporterReportPath(void) {
    if (!gInstalled) LTCrashReporterInstall();
    if (!gCrashPath[0]) return nil;
    return [NSString stringWithUTF8String:gCrashPath];
}

void LTCrashReporterMarkLaunchComplete(void) {
    if (!gInstalled) LTCrashReporterInstall();
    NSString *line = [NSString stringWithFormat:@"[%@] LAUNCH COMPLETE\n", [NSDate date]];
    LTCRWriteCString(gLogPath, [line UTF8String], NO);
}
