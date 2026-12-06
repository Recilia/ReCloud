#import "LTAppDelegate.h"
#import "LTSearchViewController.h"
#import "LTLibraryViewController.h"
#import "LTHomeViewController.h"
#import "LTSettingsViewController.h"
#import "LTPlayerViewController.h"
#import "LTPlayerController.h"
#import "LTTabBarController.h"
#import "LTSplitContainerViewController.h"
#import "LTGraphics.h"
#import "LTDebugSettings.h"
#import "LTiPodViewController.h"
#import "LTOneHandedMode.h"
#import "LTAppIcon.h"
#import "LTTheme.h"
#import "LTTransitionSettings.h"
#import "LTLog.h"
#import "LTCrashReporter.h"
#import "LTCrashReportViewController.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

@interface LTAppDelegate ()
@property (nonatomic, assign) BOOL remoteCommandsEnabled;
@end

@implementation LTAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    LTCrashReporterBreadcrumb(@"didFinishLaunching begin");

    // If the previous launch died, show the report instead of the normal UI.
    // That makes the fault readable on the device itself, with no log pulling.
    NSString *report = LTCrashReporterPendingReport();
    if (report.length) {
        LTCrashReporterBreadcrumb(@"showing pending crash report");
        [self presentCrashReport:report];
        return YES;
    }

    [self startNormalUI];
    return YES;
}

// The normal launch path. Split out so the crash-report screen can hand over to
// it after the user taps Continue. Every step leaves a breadcrumb, and the whole
// body is wrapped so an Objective-C exception is reported instead of killing
// the app before anything is on screen.
- (void)startNormalUI {
    @try {
        LTCrashReporterBreadcrumb(@"startNormalUI begin");

        AVAudioSession *session = [AVAudioSession sharedInstance];
        [session setCategory:AVAudioSessionCategoryPlayback error:NULL];
        [session setActive:YES error:NULL];
        LTCrashReporterBreadcrumb(@"audio session ready");

        LTLog(@"APP didFinishLaunching");
        [[UIApplication sharedApplication] beginReceivingRemoteControlEvents];
        [self setupRemoteCommandCenter];
        LTCrashReporterBreadcrumb(@"remote commands ready");
        [self becomeFirstResponder];

        self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
        LTCrashReporterBreadcrumb(@"window created");

        [LTAppDelegate applyThemeAppearance];
        LTCrashReporterBreadcrumb(@"theme appearance applied");
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(themeModeDidChange:)
                                                     name:LTThemeModeDidChangeNotification
                                                   object:nil];

        UIViewController *root = nil;
        if ([LTiPodViewController isEnabled]) {
            root = [[LTiPodViewController alloc] init];
        } else {
            root = [LTAppDelegate standardRootViewController];
        }
        LTCrashReporterBreadcrumb(@"root built: %@", NSStringFromClass([root class]));
        self.window.rootViewController = root;
        [self.window makeKeyAndVisible];
        LTCrashReporterBreadcrumb(@"window visible");

        [LTAppDelegate applyDisplayModeAnimated:NO];
        LTCrashReporterBreadcrumb(@"display mode applied");
        LTCrashReporterMarkLaunchComplete();
    } @catch (NSException *exception) {
        LTCrashReporterRecordException(exception);
        LTCrashReporterBreadcrumb(@"startNormalUI exception: %@ %@", exception.name, exception.reason);
        [self presentFatalError:exception];
    }
}

- (void)presentCrashReport:(NSString *)report {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    LTCrashReportViewController *controller = [[LTCrashReportViewController alloc] initWithReport:report];
    __weak LTAppDelegate *weakSelf = self;
    controller.onContinue = ^{
        LTCrashReporterClear();
        [weakSelf startNormalUI];
    };
    self.window.rootViewController = controller;
    [self.window makeKeyAndVisible];
}

// Last-resort screen for an exception thrown while building the normal UI. The
// report is already in Documents, but showing it keeps the device usable.
- (void)presentFatalError:(NSException *)exception {
    if (!self.window) {
        self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    }
    UIViewController *controller = [[UIViewController alloc] init];
    controller.view.backgroundColor = [UIColor whiteColor];

    UILabel *label = [[UILabel alloc] initWithFrame:CGRectInset(controller.view.bounds, 20, 80)];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    label.numberOfLines = 0;
    label.font = [UIFont systemFontOfSize:14];
    label.textColor = [UIColor blackColor];
    label.backgroundColor = [UIColor clearColor];
    label.text = [NSString stringWithFormat:
                  @"Re:Cloud could not finish starting.\n\n%@\n%@\n\n"
                  @"A report was saved to %@.",
                  exception.name ?: @"(unknown)", exception.reason ?: @"",
                  LTCrashReporterReportPath() ?: @"the app's storage"];
    [controller.view addSubview:label];

    self.window.rootViewController = controller;
    [self.window makeKeyAndVisible];
}

// The standard tab-bar root, wrapped in the iPad split container when running
// on iPad. Kept in sync with LTiPodViewController.makeStandardRoot.
// Colors the global chrome (nav bars, toolbars, tab bar, status bar) for the
// active theme. Called before the root hierarchy is built and re-applied on
// every theme change, since UIAppearance only affects newly created views.
+ (void)applyThemeAppearance {
    @try {
        BOOL dark = [LTTheme isDark];

        UINavigationBar *navAppearance = [UINavigationBar appearance];
        // -barTintColor is iOS 7+. On iOS 6 the barStyle/tintColor pair below is
        // all UIKit offers; sending setBarTintColor: there is an unrecognized
        // selector and takes the app down during launch.
        BOOL hasBarTint = [UINavigationBar instancesRespondToSelector:@selector(setBarTintColor:)];
        if (dark) {
            navAppearance.barStyle = UIBarStyleBlack;
            if (hasBarTint) navAppearance.barTintColor = [LTTheme background];
            navAppearance.tintColor = [LTTheme text];
        } else {
            navAppearance.barStyle = UIBarStyleDefault;
            if (hasBarTint) navAppearance.barTintColor = [UIColor whiteColor];
            navAppearance.tintColor = [LTTheme accent];
        }

        UIToolbar *toolbarAppearance = [UIToolbar appearance];
        toolbarAppearance.barStyle = dark ? UIBarStyleBlack : UIBarStyleDefault;
        toolbarAppearance.tintColor = dark ? [LTTheme text] : [LTTheme accent];

        UITabBar *tabBarAppearance = [UITabBar appearance];
        if ([UITabBar instancesRespondToSelector:@selector(setBarTintColor:)]) {
            tabBarAppearance.barTintColor = dark ? [LTTheme background] : [UIColor whiteColor];
        }
        tabBarAppearance.tintColor = [LTTheme accent];
        // -translucent is iOS 7+ on UITabBar. Ask the class directly: the
        // appearance proxy's -respondsToSelector: is not guaranteed to consult
        // the customisable class on iOS 6, and sending the setter would abort.
        if ([UITabBar instancesRespondToSelector:@selector(setTranslucent:)]) {
            tabBarAppearance.translucent = NO;
        }

        // UIStatusBarStyleBlackOpaque is the iOS 6 "light text" value; iOS 7+
        // needs UIStatusBarStyleLightContent or the clock stays black on the
        // near-black navigation bar.
        BOOL modernStatusBar = [UIDevice currentDevice].systemVersion.intValue >= 7;
        UIStatusBarStyle statusStyle = UIStatusBarStyleDefault;
        if (dark) {
            statusStyle = modernStatusBar ? UIStatusBarStyleLightContent : UIStatusBarStyleBlackOpaque;
        }
        [[UIApplication sharedApplication] setStatusBarStyle:statusStyle animated:NO];
    } @catch (NSException *exception) {
        // A theme that cannot be applied must not take the app down; UIKit's
        // default look is a safe fallback.
        LTCrashReporterBreadcrumb(@"applyThemeAppearance exception: %@ %@",
                                  exception.name, exception.reason);
    }
}

// Rebuild the whole root hierarchy so every view re-runs viewDidLoad with the
// new palette. This is the only reliable way to re-theme the app on old SDKs,
// where views bake their colors in at creation time. The selected tab is kept.
- (void)themeModeDidChange:(NSNotification *)notification {
    UIViewController *root = self.window.rootViewController;
    if ([root isKindOfClass:[LTiPodViewController class]]) {
        // iPod mode owns its own rendering; let it pick up the change itself.
        return;
    }
    LTLog(@"THEME mode changed, rebuilding root");
    LTTabBarController *oldTab = nil;
    if ([root isKindOfClass:[LTTabBarController class]]) {
        oldTab = (LTTabBarController *)root;
    } else if ([root isKindOfClass:[LTSplitContainerViewController class]]) {
        oldTab = ((LTSplitContainerViewController *)root).tabController;
    }
    NSInteger previousIndex = oldTab ? (NSInteger)oldTab.selectedIndex : 0;

    [LTAppDelegate applyThemeAppearance];
    UIViewController *newRoot = [LTAppDelegate standardRootViewController];
    self.window.rootViewController = newRoot;
    LTTabBarController *newTab = nil;
    if ([newRoot isKindOfClass:[LTTabBarController class]]) {
        newTab = (LTTabBarController *)newRoot;
    } else if ([newRoot isKindOfClass:[LTSplitContainerViewController class]]) {
        newTab = ((LTSplitContainerViewController *)newRoot).tabController;
    }
    if (newTab && previousIndex >= 0 && previousIndex < (NSInteger)newTab.viewControllers.count) {
        newTab.selectedIndex = previousIndex;
    }
    [LTAppDelegate applyDisplayModeAnimated:NO];
}

+ (UIViewController *)standardRootViewController {    LTTabBarController *tabBar = [LTAppDelegate makeTabBarController];
    if ([LTSplitContainerViewController isSupported]) {
        return [[LTSplitContainerViewController alloc] initWithTabController:tabBar];
    }
    return tabBar;
}

+ (LTTabBarController *)makeTabBarController {
    NSMutableArray *controllers = [NSMutableArray array];

    LTHomeViewController *home = [[LTHomeViewController alloc] init];
    home.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Home" image:[LTGraphics homeIcon] tag:0];
    UINavigationController *homeNav = [[UINavigationController alloc] initWithRootViewController:home];
    [controllers addObject:homeNav];

    LTSearchViewController *search = [[LTSearchViewController alloc] initWithType:@"songs"];
    search.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Search" image:[LTGraphics searchIcon] tag:0];
    UINavigationController *searchNav = [[UINavigationController alloc] initWithRootViewController:search];
    [controllers addObject:searchNav];

    LTLibraryViewController *library = [[LTLibraryViewController alloc] init];
    library.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Library" image:[LTGraphics libraryIcon] tag:0];
    UINavigationController *libraryNav = [[UINavigationController alloc] initWithRootViewController:library];
    [controllers addObject:libraryNav];

    LTSettingsViewController *settings = [[LTSettingsViewController alloc] init];
    settings.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Settings" image:[LTGraphics settingsIcon] tag:0];
    UINavigationController *settingsNav = [[UINavigationController alloc] initWithRootViewController:settings];
    [controllers addObject:settingsNav];

    LTPlayerViewController *nowPlaying = [[LTPlayerViewController alloc] init];
    nowPlaying.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Now Playing"
                                                          image:[LTGraphics playIcon]
                                                            tag:0];
    UINavigationController *nowPlayingNav = [[UINavigationController alloc] initWithRootViewController:nowPlaying];
    [controllers addObject:nowPlayingNav];

    LTTabBarController *tabBar = [[LTTabBarController alloc] init];
    tabBar.viewControllers = controllers;
    return tabBar;
}

+ (void)applyDisplayModeAnimated:(BOOL)animated {
    UIWindow *window = [(LTAppDelegate *)[[UIApplication sharedApplication] delegate] window];
    if (!window) return;
    UIView *root = window.rootViewController.view;
    if (!root) return;

    if (animated) {
        [LTTransitionSettings animateWithDuration:0.35f animations:^{
            [LTAppDelegate applyDisplayModeOnce:window root:root];
        }];
    } else {
        [LTAppDelegate applyDisplayModeOnce:window root:root];
    }
}

+ (void)applyDisplayModeOnce:(UIWindow *)window root:(UIView *)root {
    CGRect screen = window.bounds;
    // One-handed mode takes priority: it draws the classic 320x480 layout, but
    // pinned to a bottom corner instead of centered.
    BOOL oneHanded = [LTOneHandedMode isActive];
    BOOL forceNonWide = [LTDebugSettings forceNonWidescreen];
    BOOL forceWide = [LTDebugSettings forceWidescreen];

    CGFloat virtualW = screen.size.width;
    CGFloat virtualH = screen.size.height;
    if (oneHanded) {
        CGSize handSize = [LTOneHandedMode virtualSize];
        virtualW = handSize.width;
        virtualH = handSize.height;
    } else if (forceNonWide) {
        virtualW = 320.0f;
        virtualH = 480.0f;
    } else if (forceWide) {
        virtualW = 320.0f;
        virtualH = 568.0f;
    }

    BOOL forced = (virtualW != screen.size.width || virtualH != screen.size.height);

    root.transform = CGAffineTransformMake(1.0f, 0.0f, 0.0f, 1.0f, 0.0f, 0.0f);
    if (forced) {
        if (oneHanded) {
            root.frame = [LTOneHandedMode frameInBounds:screen];
        } else {
            root.frame = CGRectMake(round((screen.size.width - virtualW) / 2.0f),
                                    round((screen.size.height - virtualH) / 2.0f),
                                    virtualW, virtualH);
        }
        CGFloat scale = MIN(screen.size.width / virtualW, screen.size.height / virtualH);
        if (scale < 1.0f) {
            root.transform = CGAffineTransformMakeScale(scale, scale);
        }
        window.backgroundColor = [UIColor blackColor];
        root.autoresizingMask = UIViewAutoresizingNone;
    } else {
        root.frame = window.bounds;
        window.backgroundColor = nil;
        root.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    }
}

- (void)applicationWillResignActive:(UIApplication *)application {
    LTLog(@"APP willResignActive");
    [[AVAudioSession sharedInstance] setActive:YES error:NULL];
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    LTLog(@"APP didEnterBackground");
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setActive:YES error:NULL];
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    LTLog(@"APP didBecomeActive");
    // Here rather than in didFinishLaunching: setAlternateIconName: is unreliable
    // before the app is frontmost. The defaults flag keeps it to one attempt.
    [LTAppIcon applyModernIconIfNeeded];
    [self becomeFirstResponder];
}

- (BOOL)canBecomeFirstResponder {
    return YES;
}

- (void)setupRemoteCommandCenter {
    // MPRemoteCommandCenter only exists from iOS 7.1. Writing the class name
    // directly would make dyld bind _OBJC_CLASS_$_MPRemoteCommandCenter as a
    // *strong* import, and on iOS 6 dyld then aborts the whole process with
    // "Symbol not found" before -main even runs. Looking it up by name keeps
    // the dependency optional, so iOS 6 simply skips the remote commands.
    Class centerClass = NSClassFromString(@"MPRemoteCommandCenter");
    if (!centerClass) return;
    MPRemoteCommandCenter *center = [centerClass sharedCommandCenter];
    self.remoteCommandsEnabled = YES;

    [center.playCommand addTarget:self action:@selector(remotePlayCommand:)];
    [center.pauseCommand addTarget:self action:@selector(remotePauseCommand:)];
    [center.togglePlayPauseCommand addTarget:self action:@selector(remoteTogglePlayPauseCommand:)];
    [center.nextTrackCommand addTarget:self action:@selector(remoteNextCommand:)];
    [center.previousTrackCommand addTarget:self action:@selector(remotePreviousCommand:)];

    // iOS draws a 15s skip pair *instead of* previous/next as soon as the skip
    // commands are enabled with preferred intervals — that is what put ⏪15 /
    // 15⏩ on the lock screen on 9.3.6, not a version check. They stay
    // unregistered so the transport is always Prev / Play-Pause / Next; the
    // scrubber comes from changePlaybackPositionCommand and in-app 15s seeking
    // is unaffected.
    if ([center respondsToSelector:@selector(changePlaybackPositionCommand)]) {
        [center.changePlaybackPositionCommand addTarget:self action:@selector(remoteChangePlaybackPositionCommand:)];
    }
}

- (MPRemoteCommandHandlerStatus)remotePlayCommand:(MPRemoteCommandEvent *)event {
    [[LTPlayerController sharedController] playMovie];
    return MPRemoteCommandHandlerStatusSuccess;
}

- (MPRemoteCommandHandlerStatus)remotePauseCommand:(MPRemoteCommandEvent *)event {
    [[LTPlayerController sharedController] pausePlayback];
    return MPRemoteCommandHandlerStatusSuccess;
}

- (MPRemoteCommandHandlerStatus)remoteTogglePlayPauseCommand:(MPRemoteCommandEvent *)event {
    [[LTPlayerController sharedController] togglePlayPause];
    return MPRemoteCommandHandlerStatusSuccess;
}

- (MPRemoteCommandHandlerStatus)remoteNextCommand:(MPRemoteCommandEvent *)event {
    [[LTPlayerController sharedController] nextTrack];
    return MPRemoteCommandHandlerStatusSuccess;
}

// Lock screen "rewind": back to the previous track from the first tap, even
// mid-song (see -rewindToPreviousTrack).
- (MPRemoteCommandHandlerStatus)remotePreviousCommand:(MPRemoteCommandEvent *)event {
    [[LTPlayerController sharedController] rewindToPreviousTrack];
    return MPRemoteCommandHandlerStatusSuccess;
}

- (MPRemoteCommandHandlerStatus)remoteChangePlaybackPositionCommand:(MPChangePlaybackPositionCommandEvent *)event {
    [[LTPlayerController sharedController] seekToTime:event.positionTime];
    return MPRemoteCommandHandlerStatusSuccess;
}

- (void)remoteControlReceivedWithEvent:(UIEvent *)event {
    if (self.remoteCommandsEnabled) return;
    LTPlayerController *controller = [LTPlayerController sharedController];
    switch (event.subtype) {
        case UIEventSubtypeRemoteControlPlay:
        case UIEventSubtypeRemoteControlStop:
            [controller playMovie];
            break;
        case UIEventSubtypeRemoteControlPause:
            [controller pausePlayback];
            break;
        case UIEventSubtypeRemoteControlTogglePlayPause:
            [controller togglePlayPause];
            break;
        case UIEventSubtypeRemoteControlNextTrack:
            [controller nextTrack];
            break;
        case UIEventSubtypeRemoteControlPreviousTrack:
            [controller rewindToPreviousTrack];
            break;
        case UIEventSubtypeRemoteControlBeginSeekingForward:
        case UIEventSubtypeRemoteControlEndSeekingForward:
        case UIEventSubtypeRemoteControlBeginSeekingBackward:
        case UIEventSubtypeRemoteControlEndSeekingBackward:
            break;
        default:
            break;
    }
}

@end
