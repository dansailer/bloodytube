#include "display_awake.h"
#import <Cocoa/Cocoa.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#include <pthread.h>
#include <stdbool.h>
#include <stdlib.h>
#include <unistd.h>

enum { MAIN_HIDDEN = 1, PIP_PRESENT = 2, PIP_HIDDEN = 4 };

static pthread_mutex_t awake_lock = PTHREAD_MUTEX_INITIALIZER;
static IOPMAssertionID assertion = kIOPMAssertionID_Invalid;
static bool held = false;
static int32_t awake_fd = -1;
static NSMutableArray<id> *awake_observers;

static void release_awake(void) {
    if (!held) return;
    IOPMAssertionRelease(assertion);
    assertion = kIOPMAssertionID_Invalid;
    held = false;
}

static void hold_awake(void) {
    if (held) return;
    IOPMAssertionID created = kIOPMAssertionID_Invalid;
    IOReturn result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep, kIOPMAssertionLevelOn, CFSTR("BloodyTube video playback"), &created);
    if (result != kIOReturnSuccess) return;
    assertion = created;
    held = true;
}

void bym_awake_set(int32_t on) {
    pthread_mutex_lock(&awake_lock);
    if (on) hold_awake(); else release_awake();
    pthread_mutex_unlock(&awake_lock);
}

static BOOL is_pip_window(NSWindow *w) {
    Class panel = NSClassFromString(@"UiPanel");
    return panel && [w isKindOfClass:panel] && w.level == NSFloatingWindowLevel;
}

static NSWindow *main_awake_window(void) {
    NSWindow *fallback = nil;
    for (NSWindow *w in NSApp.windows) {
        if (is_pip_window(w) || !(w.styleMask & NSWindowStyleMaskTitled)) continue;
        if ([w.title isEqualToString:@"BloodyTube"]) return w;
        if (!fallback && ![w isKindOfClass:NSPanel.class] && (w.miniaturized || w.canBecomeMainWindow)) fallback = w;
    }
    return fallback;
}

int32_t bym_awake_windows(void) {
    @autoreleasepool {
        BOOL hidden = NSApp.hidden;
        int32_t facts = hidden || main_awake_window().miniaturized ? MAIN_HIDDEN : 0;
        for (NSWindow *w in NSApp.windows) {
            if (!is_pip_window(w)) continue;
            facts |= PIP_PRESENT;
            if (w.miniaturized || (hidden && !w.visible)) facts |= PIP_HIDDEN;
        }
        return facts;
    }
}

static void ring_awake(void) {
    pthread_mutex_lock(&awake_lock);
    if (awake_fd >= 0) {
        ssize_t rung = write(awake_fd, "", 1);
        (void)rung;
    }
    pthread_mutex_unlock(&awake_lock);
}

static void exit_awake(void) { bym_awake_set(0); }

void bym_awake_open(int32_t wake_fd) {
    @autoreleasepool {
        bym_awake_close();
        static dispatch_once_t once;
        dispatch_once(&once, ^{ atexit(exit_awake); });
        pthread_mutex_lock(&awake_lock);
        awake_fd = wake_fd;
        pthread_mutex_unlock(&awake_lock);
        awake_observers = [NSMutableArray array];
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        NSArray<NSNotificationName> *names = @[
            NSApplicationDidHideNotification,
            NSApplicationDidUnhideNotification,
            NSWindowDidMiniaturizeNotification,
            NSWindowDidDeminiaturizeNotification,
            NSWindowWillCloseNotification,
            NSWindowDidBecomeKeyNotification
        ];
        for (NSNotificationName name in names) {
            [awake_observers addObject:[center addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
                (void)note;
                ring_awake();
            }]];
        }
        [awake_observers addObject:[center addObserverForName:NSApplicationWillTerminateNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            (void)note;
            bym_awake_set(0);
        }]];
    }
}

void bym_awake_close(void) {
    @autoreleasepool {
        for (id observer in awake_observers) [NSNotificationCenter.defaultCenter removeObserver:observer];
        awake_observers = nil;
        pthread_mutex_lock(&awake_lock);
        awake_fd = -1;
        release_awake();
        pthread_mutex_unlock(&awake_lock);
    }
}
