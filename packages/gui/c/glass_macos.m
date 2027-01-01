#import <Cocoa/Cocoa.h>
#import <QuartzCore/CAMetalLayer.h>
#import <QuartzCore/CATransaction.h>
#import <objc/runtime.h>
#include <stdatomic.h>
#import <CoreVideo/CoreVideo.h>

static void menu_observe(void);

static atomic_int glass_seen = 1;
static atomic_int main_seen = 1;

static void look_again(void) {
    int seen = 0, main = 0;
    for (NSWindow *w in NSApp.windows) {
        if (!(w.occlusionState & NSWindowOcclusionStateVisible)) continue;
        seen = 1;
        if (w.styleMask & NSWindowStyleMaskTitled) main = 1;
    }
    atomic_store(&glass_seen, seen);
    atomic_store(&main_seen, main);
}

typedef struct { float x, y, w, h; } Frame;
typedef struct { float px, py; uint32_t held; Frame frame, area; } FloatFacts;

static __weak NSWindow *pane;

static Frame frame_of(NSRect r) { return (Frame){ (float)r.origin.x, (float)r.origin.y, (float)r.size.width, (float)r.size.height }; }

static NSWindow *find_pane(void) {
    Class panel = NSClassFromString(@"UiPanel");
    for (NSWindow *w in NSApp.windows) {
        if (panel && [w isKindOfClass:panel] && w.level == NSFloatingWindowLevel) return w;
    }
    return nil;
}

void bym_glass_look_again(void) { @autoreleasepool { look_again(); } }

void bym_glass_float_dress(void) {
    @autoreleasepool {
        NSWindow *w = find_pane();
        pane = w;
        if (!w) return;
        w.canHide = NO;
        w.hasShadow = YES;
        CALayer *root = w.contentView.layer;
        root.cornerRadius = 12.0;
        root.cornerCurve = kCACornerCurveContinuous;
        root.masksToBounds = YES;
        [w invalidateShadow];
        look_again();
    }
}

int bym_glass_float_look(FloatFacts *out) {
    @autoreleasepool {
        NSWindow *w = pane;
        if (!w || !out) return 0;
        NSPoint at = NSEvent.mouseLocation;
        NSScreen *screen = w.screen ?: NSScreen.mainScreen;
        out->px = (float)at.x;
        out->py = (float)at.y;
        out->held = (uint32_t)(NSEvent.pressedMouseButtons & 1u);
        out->frame = frame_of(w.frame);
        out->area = frame_of(screen ? screen.visibleFrame : w.frame);
        return 1;
    }
}

void bym_glass_float_place(float x, float y, float wide, float high) {
    @autoreleasepool {
        NSWindow *w = pane;
        NSRect to = NSMakeRect(x, y, wide, high);
        if (!w || NSEqualRects(to, w.frame)) return;
        if (NSEqualSizes(to.size, w.frame.size)) { [w setFrameOrigin:to.origin]; return; }
        [w setFrame:to display:NO];
        [w invalidateShadow];
    }
}

void bym_glass_float_home(void) {
    @autoreleasepool {
        [NSApp unhide:nil];
        for (NSWindow *w in NSApp.windows) {
            if (!(w.styleMask & NSWindowStyleMaskTitled) || !(w.miniaturized || w.canBecomeMainWindow)) continue;
            if (w.miniaturized) [w deminiaturize:nil];
            [w makeKeyAndOrderFront:nil];
        }
        [NSApp activateIgnoringOtherApps:YES];
    }
}

static void (*set_count)(id, SEL, NSUInteger);

static void set_two(id layer, SEL name, NSUInteger count) { set_count(layer, name, MIN(count, 2)); }

static void spare_buffers(void) {
    Method m = class_getInstanceMethod(CAMetalLayer.class, @selector(setMaximumDrawableCount:));
    if (!m || set_count) return;
    set_count = (void (*)(id, SEL, NSUInteger))method_getImplementation(m);
    method_setImplementation(m, (IMP)set_two);
}

void bym_glass_settle(void) {
    @autoreleasepool {
        spare_buffers();
        menu_observe();
        [NSNotificationCenter.defaultCenter addObserverForName:NSWindowDidChangeOcclusionStateNotification
                                                       object:nil
                                                        queue:NSOperationQueue.mainQueue
                                                   usingBlock:^(NSNotification *note) {
                                                       (void)note;
                                                       look_again();
                                                   }];
    }
}

void bym_glass_keep_title_bar(void) {}

int bym_glass_seen(void) { return atomic_load(&glass_seen); }

int bym_glass_main_seen(void) { return atomic_load(&main_seen); }

int bym_glass_calm(void) {
    @autoreleasepool {
        return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion ? 1 : 0;
    }
}

static uint64_t menu_box = 0;
static uint64_t menu_slot_id = 0;
static BOOL menu_tracking = NO;
static BOOL menu_shown = NO;
static NSTimer *menu_timer = nil;
static NSView *menu_clip = nil;
static CALayer *menu_film = nil;
static CVPixelBufferRef menu_held = NULL;
static uint8_t *menu_pixels = NULL;
static size_t menu_pixels_len = 0;

extern uint64_t bym_menu_pull(uint64_t box, uint32_t phase, float w, float h, float *out, size_t out_len, uint8_t *pixels, size_t pixels_len);

uint64_t bym_glass_menu_slot(void) { return menu_slot_id; }

void bym_glass_menu_keep(uint64_t box) { menu_slot_id = box; }

static NSWindow *menu_main_window(void) {
    for (NSWindow *w in NSApp.windows) {
        if ((w.styleMask & NSWindowStyleMaskTitled) && w.contentView && (w.isVisible || w.isMiniaturized)) return w;
    }
    return nil;
}

static void menu_release_held(void) {
    if (menu_held) CVPixelBufferRelease(menu_held);
    menu_held = NULL;
}

static void menu_hide(void) {
    [menu_timer invalidate];
    menu_timer = nil;
    if (menu_clip) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        menu_film.contents = nil;
        [menu_clip removeFromSuperview];
        [CATransaction commit];
    }
    menu_clip = nil;
    menu_film = nil;
    menu_shown = NO;
    menu_release_held();
}

static CVPixelBufferRef menu_from_pixels(const uint8_t *src, size_t wide, size_t high) {
    CVPixelBufferRef pb = NULL;
    NSDictionary *attrs = @{ (id)kCVPixelBufferIOSurfacePropertiesKey: @{}, (id)kCVPixelBufferCGImageCompatibilityKey: @YES };
    if (CVPixelBufferCreate(NULL, wide, high, kCVPixelFormatType_32BGRA, (__bridge CFDictionaryRef)attrs, &pb) != kCVReturnSuccess || !pb) return NULL;
    CVPixelBufferLockBaseAddress(pb, 0);
    uint8_t *dst = CVPixelBufferGetBaseAddress(pb);
    size_t stride = CVPixelBufferGetBytesPerRow(pb);
    if (dst) {
        for (size_t y = 0; y < high; y++) memcpy(dst + y * stride, src + y * wide * 4, wide * 4);
    }
    CVPixelBufferUnlockBaseAddress(pb, 0);
    return pb;
}

static void menu_tick(uint32_t phase) {
    if (!menu_box) return;
    float out[11] = { 0 };
    NSWindow *main = menu_main_window();
    if (!main) { menu_hide(); return; }
    NSSize size = main.contentView.bounds.size;
    uint64_t got = bym_menu_pull(menu_box, phase, (float)size.width, (float)size.height, out, 11, menu_pixels, menu_pixels_len);
    if (got == 2 && out[10] == 2.0f) {
        size_t need = (size_t)out[7] * (size_t)out[8] * 4;
        if (need > menu_pixels_len) {
            uint8_t *grown = realloc(menu_pixels, need);
            if (!grown) { menu_hide(); return; }
            menu_pixels = grown;
            menu_pixels_len = need;
            got = bym_menu_pull(menu_box, 1, (float)size.width, (float)size.height, out, 11, menu_pixels, menu_pixels_len);
        }
    }
    if (!got) {
        if (phase == 0) menu_hide();
        return;
    }
    NSWindow *target = out[9] == 1.0f ? find_pane() : main;
    if (!target || !target.contentView || !target.isVisible) { menu_hide(); return; }
    CVPixelBufferRef pb = NULL;
    if (out[10] == 1.0f) {
        CVPixelBufferRef native = (CVPixelBufferRef)(uintptr_t)got;
        if (CFGetTypeID(native) != CVPixelBufferGetTypeID()) return;
        pb = CVPixelBufferRetain(native);
    } else if (out[10] == 2.0f) {
        pb = menu_from_pixels(menu_pixels, (size_t)out[7], (size_t)out[8]);
    }
    if (!pb) return;
    IOSurfaceRef surface = CVPixelBufferGetIOSurface(pb);
    if (!surface) { CVPixelBufferRelease(pb); return; }
    NSView *root = target.contentView;
    CGFloat height = root.bounds.size.height;
    CGFloat width = root.bounds.size.width;
    CGFloat clip_top = out[5];
    CGFloat clip_bottom = out[6] > 0 ? MIN((CGFloat)out[6], height) : height;
    if (clip_bottom <= clip_top) { CVPixelBufferRelease(pb); menu_hide(); return; }
    if (!menu_clip || menu_clip.superview != root) {
        [menu_clip removeFromSuperview];
        menu_clip = [[NSView alloc] initWithFrame:NSZeroRect];
        menu_clip.wantsLayer = YES;
        menu_clip.layer.masksToBounds = YES;
        menu_film = [CALayer layer];
        menu_film.contentsGravity = kCAGravityResize;
        [menu_clip.layer addSublayer:menu_film];
        [root addSubview:menu_clip positioned:NSWindowAbove relativeTo:nil];
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    menu_clip.frame = NSMakeRect(0, height - clip_bottom, width, clip_bottom - clip_top);
    menu_film.frame = CGRectMake(out[0], clip_bottom - (CGFloat)out[1] - (CGFloat)out[3], out[2], out[3]);
    menu_film.cornerRadius = out[4];
    menu_film.cornerCurve = kCACornerCurveContinuous;
    menu_film.masksToBounds = YES;
    menu_film.contentsScale = target.backingScaleFactor;
    menu_film.contents = (__bridge id)surface;
    [CATransaction commit];
    menu_release_held();
    menu_held = pb;
    menu_shown = YES;
}

static void menu_begin(void) {
    if (menu_tracking || !menu_box) return;
    menu_tracking = YES;
    menu_tick(0);
    if (!menu_shown) return;
    menu_timer = [NSTimer timerWithTimeInterval:1.0 / 60.0 repeats:YES block:^(NSTimer *t) {
        (void)t;
        menu_tick(1);
    }];
    [[NSRunLoop mainRunLoop] addTimer:menu_timer forMode:NSRunLoopCommonModes];
}

static void menu_finish(void) {
    if (!menu_tracking) return;
    menu_tracking = NO;
    [menu_timer invalidate];
    menu_timer = nil;
    if (menu_box) {
        float out[11] = { 0 };
        (void)bym_menu_pull(menu_box, 2, 0, 0, out, 11, NULL, 0);
    }
    if (!menu_shown) return;
    NSView *clip = menu_clip;
    CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopDefaultMode, ^{
        if (!menu_tracking && menu_clip == clip) menu_hide();
    });
    CFRunLoopWakeUp(CFRunLoopGetMain());
}

static void menu_observe(void) {
    CFRunLoopObserverRef observer = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopEntry | kCFRunLoopExit, true, 0, ^(CFRunLoopObserverRef o, CFRunLoopActivity activity) {
        (void)o;
        if (activity == kCFRunLoopEntry) menu_begin();
        else menu_finish();
    });
    if (!observer) return;
    CFRunLoopAddObserver(CFRunLoopGetMain(), observer, (__bridge CFStringRef)NSEventTrackingRunLoopMode);
    CFRelease(observer);
}

void bym_glass_menu_offer(uint64_t box) {
    menu_box = box;
    if (!menu_tracking && menu_shown) menu_hide();
}
