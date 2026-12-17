/*
 * StarterTweak — a small, complete Theos tweak you can rename and build on.
 *
 * What it does:
 *   After every respring, SpringBoard shows a short welcome alert.
 *   The message and an on/off switch live in Settings → StarterTweak
 *   (see Preferences/ for the Settings bundle).
 *
 * How it fits together:
 *   - This file is written in Logos, Theos' Objective-C hooking language.
 *     %hook / %end declares a hook, and %orig calls the original method.
 *   - Preferences are stored by the Settings bundle in the "com.wyrick.startertweak"
 *     preference domain and read here with CFPreferences.
 *   - When a preference changes, the Settings bundle posts a Darwin notification
 *     ("com.wyrick.startertweak/preferences.changed") so this tweak can reload
 *     without a respring.
 */

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <SpringBoard/SpringBoard.h>

// Must match the "defaults" keys in Preferences/Resources/Root.plist.
#define PREFS_DOMAIN "com.wyrick.startertweak"
#define PREFS_CHANGED_NOTIFICATION "com.wyrick.startertweak/preferences.changed"

#define DEFAULT_MESSAGE @"Hello from StarterTweak!"

// Cached copies of the preferences, so hooks do not hit disk on every call.
static BOOL gEnabled = YES;
static NSString *gMessage = DEFAULT_MESSAGE;

static void reloadPreferences(void) {
    // Make sure we see values written by the Settings bundle.
    CFPreferencesAppSynchronize(CFSTR(PREFS_DOMAIN));

    // "enabled" (BOOL, defaults to YES)
    CFPropertyListRef enabledValue = CFPreferencesCopyAppValue(CFSTR("enabled"), CFSTR(PREFS_DOMAIN));
    if (enabledValue != NULL) {
        gEnabled = [(__bridge NSNumber *)enabledValue boolValue];
        CFRelease(enabledValue);
    } else {
        gEnabled = YES;
    }

    // "message" (NSString, defaults to DEFAULT_MESSAGE)
    NSString *message = DEFAULT_MESSAGE;
    CFPropertyListRef messageValue = CFPreferencesCopyAppValue(CFSTR("message"), CFSTR(PREFS_DOMAIN));
    if (messageValue != NULL) {
        if (CFGetTypeID(messageValue) == CFStringGetTypeID()) {
            message = (__bridge_transfer NSString *)messageValue;
        } else {
            CFRelease(messageValue);
        }
    }
    if (message.length == 0) {
        message = DEFAULT_MESSAGE;
    }
    gMessage = message;
}

static void preferencesChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    // Darwin notifications can arrive on any thread; preferences are read on the main queue.
    dispatch_async(dispatch_get_main_queue(), ^{
        reloadPreferences();
    });
}

// MARK: - Showing the alert

static UIWindow *gAlertWindow = nil;

static UIViewController *topViewController(void) {
    // Collect windows from every connected scene (UIApplication.windows is deprecated on iOS 15+,
    // and Theos compiles tweaks with deprecation warnings treated as errors).
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            [windows addObjectsFromArray:((UIWindowScene *)scene).windows];
        }
    }

    UIWindow *keyWindow = nil;
    for (UIWindow *window in windows) {
        if (window.isKeyWindow) {
            keyWindow = window;
            break;
        }
    }
    if (keyWindow == nil) {
        keyWindow = windows.firstObject;
    }

    UIViewController *controller = keyWindow.rootViewController;
    while (controller.presentedViewController != nil) {
        controller = controller.presentedViewController;
    }
    return controller;
}

static void showWelcomeAlert(NSString *message) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"StarterTweak"
                                                                       message:message
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];

        UIViewController *presenter = topViewController();
        if (presenter == nil) {
            // Some SpringBoard versions do not give their main window a root view controller,
            // so fall back to a small transparent overlay window to present the alert from.
            UIWindow *window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
            window.windowLevel = UIWindowLevelAlert + 1;
            UIViewController *root = [[UIViewController alloc] init];
            root.view.backgroundColor = UIColor.clearColor;
            window.rootViewController = root;
            [window makeKeyAndVisible];
            gAlertWindow = window; // Keep a strong reference while the alert is on screen.
            presenter = root;
        }

        [presenter presentViewController:alert animated:YES completion:nil];
    });
}

// MARK: - Hook

// Declared here because it is not in Theos' SpringBoard.h header.
@interface SpringBoard (StarterTweak)
- (void)applicationDidFinishLaunching:(UIApplication *)application;
@end

%hook SpringBoard

- (void)applicationDidFinishLaunching:(UIApplication *)application {
    %orig; // Let SpringBoard do its normal startup first.

    reloadPreferences();
    if (!gEnabled) {
        return;
    }

    // Wait a few seconds so SpringBoard's UI is ready before presenting anything.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gEnabled) {
            showWelcomeAlert(gMessage);
        }
    });
}

%end

// MARK: - Constructor

%ctor {
    reloadPreferences();

    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL,
                                    preferencesChanged,
                                    CFSTR(PREFS_CHANGED_NOTIFICATION),
                                    NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
}
