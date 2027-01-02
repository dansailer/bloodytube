#import <Cocoa/Cocoa.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#import <objc/runtime.h>
#include <fcntl.h>
#include <unistd.h>
#undef NDEBUG
#include <assert.h>

static int created_count = 0;
static int released_count = 0;
static IOReturn create_result = kIOReturnSuccess;
static BOOL fake_minimized = NO;
static BOOL fake_hidden = NO;

static IOReturn fake_create(CFStringRef type, IOPMAssertionLevel level, CFStringRef name, IOPMAssertionID *out) {
    assert(CFEqual(type, kIOPMAssertionTypePreventUserIdleDisplaySleep));
    assert(level == kIOPMAssertionLevelOn);
    assert(CFEqual(name, CFSTR("BloodyTube video playback")));
    created_count++;
    if (create_result == kIOReturnSuccess) *out = (IOPMAssertionID)(100 + created_count);
    return create_result;
}

static IOReturn fake_release(IOPMAssertionID value) {
    assert(value == (IOPMAssertionID)(100 + created_count));
    released_count++;
    return kIOReturnSuccess;
}

#define IOPMAssertionCreateWithName fake_create
#define IOPMAssertionRelease fake_release
#include "display_awake_macos.m"
#undef IOPMAssertionCreateWithName
#undef IOPMAssertionRelease

static BOOL minimized(id self, SEL cmd) {
    (void)cmd;
    NSWindow *w = self;
    return fake_minimized && [w.title isEqualToString:@"BloodyTube"];
}

static BOOL app_hidden(id self, SEL cmd) {
    (void)self;
    (void)cmd;
    return fake_hidden;
}

@interface UiPanel : NSWindow
@end
@implementation UiPanel
@end

static void check_windows(void) {
    [NSApplication sharedApplication];
    NSRect frame = NSMakeRect(0, 0, 640, 480);
    NSWindow *main = [[NSWindow alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    main.releasedWhenClosed = NO;
    main.title = @"BloodyTube";
    assert(bym_awake_windows() == 0);

    Method mini = class_getInstanceMethod(NSWindow.class, @selector(isMiniaturized));
    Method hidden = class_getInstanceMethod(NSApplication.class, @selector(isHidden));
    IMP old_mini = method_setImplementation(mini, (IMP)minimized);
    IMP old_hidden = method_setImplementation(hidden, (IMP)app_hidden);

    fake_minimized = YES;
    assert(bym_awake_windows() == MAIN_HIDDEN);
    main.title = @"Renamed";
    assert(bym_awake_windows() == 0);
    main.title = @"BloodyTube";

    UiPanel *pip = [[UiPanel alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    pip.releasedWhenClosed = NO;
    pip.level = NSFloatingWindowLevel;
    assert(bym_awake_windows() == (MAIN_HIDDEN | PIP_PRESENT));
    fake_minimized = NO;
    fake_hidden = YES;
    assert(bym_awake_windows() == (MAIN_HIDDEN | PIP_PRESENT | PIP_HIDDEN));
    fake_hidden = NO;
    assert(bym_awake_windows() == PIP_PRESENT);

    method_setImplementation(mini, old_mini);
    method_setImplementation(hidden, old_hidden);
    [pip close];
    [main close];
}

static void drain(int fd) {
    char bytes[64];
    while (read(fd, bytes, sizeof(bytes)) > 0) {}
}

int main(void) {
    @autoreleasepool {
        int fds[2];
        assert(pipe(fds) == 0);
        fcntl(fds[0], F_SETFL, O_NONBLOCK);
        fcntl(fds[1], F_SETFL, O_NONBLOCK);
        bym_awake_open(fds[1]);
        bym_awake_set(0);
        assert(created_count == 0 && released_count == 0);
        bym_awake_set(1);
        bym_awake_set(1);
        assert(created_count == 1 && released_count == 0 && held);
        bym_awake_set(0);
        bym_awake_set(0);
        assert(created_count == 1 && released_count == 1 && !held);

        bym_awake_set(1);
        [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidMiniaturizeNotification object:nil];
        char bytes[16];
        assert(read(fds[0], bytes, sizeof(bytes)) > 0);
        [NSNotificationCenter.defaultCenter postNotificationName:NSApplicationWillTerminateNotification object:nil];
        assert(released_count == 2 && !held);

        create_result = kIOReturnError;
        bym_awake_set(1);
        assert(!held);
        bym_awake_set(0);
        assert(released_count == 2);

        create_result = kIOReturnSuccess;
        check_windows();
        bym_awake_set(1);
        bym_awake_close();
        bym_awake_close();
        assert(released_count == 3 && !held);
        drain(fds[0]);
        [NSNotificationCenter.defaultCenter postNotificationName:NSApplicationDidHideNotification object:nil];
        assert(read(fds[0], bytes, sizeof(bytes)) < 0);
        close(fds[0]);
        close(fds[1]);
    }
    return 0;
}
