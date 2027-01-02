#include "menus.h"
#import <Cocoa/Cocoa.h>
#include <pthread.h>
#include <unistd.h>

enum { MENU_ORDERS_KEPT = 32 };

static const uint32_t kSpeeds[] = { 25, 50, 75, 100, 125, 150, 175, 200 };
static const uint32_t kHeights[] = { 2160, 1440, 1080, 720, 480, 360, 240, 144 };

static struct {
    pthread_mutex_t lock;
    BymMenuOrder orders[MENU_ORDERS_KEPT];
    uint32_t count;
    int32_t wake_fd;
    BymMenuFacts facts;
} desk = { .lock = PTHREAD_MUTEX_INITIALIZER, .wake_fd = -1 };

static void push_order(uint32_t kind, uint32_t arg) {
    pthread_mutex_lock(&desk.lock);
    if (desk.wake_fd >= 0 && desk.count < MENU_ORDERS_KEPT) {
        desk.orders[desk.count++] = (BymMenuOrder){ .kind = kind, .arg = arg };
        ssize_t rung = write(desk.wake_fd, "", 1);
        (void)rung;
    }
    pthread_mutex_unlock(&desk.lock);
}

static BOOL check_enabled(uint32_t kind, BymMenuFacts f) {
    switch (kind) {
        case BYM_MENU_ACCOUNT: return f.account == BYM_ACC_OUT || f.account == BYM_ACC_IN;
        case BYM_MENU_DOWNLOAD: return (f.enabled & BYM_E_DOWNLOAD) != 0;
        case BYM_MENU_DOWNLOAD_PAGE: return (f.enabled & BYM_E_DOWNLOAD_PAGE) != 0;
        case BYM_MENU_COPY_LINK: return (f.enabled & BYM_E_COPY_LINK) != 0;
        case BYM_MENU_SAVE_SEARCH: return (f.enabled & BYM_E_SAVE_SEARCH) != 0;
        case BYM_MENU_OPEN_BROWSER: return (f.enabled & BYM_E_OPEN_BROWSER) != 0;
        case BYM_MENU_OPEN_BROWSER_AT_TIME: return (f.enabled & BYM_E_OPEN_BROWSER_TIME) != 0;
        case BYM_MENU_RELOAD: return (f.enabled & BYM_E_RELOAD) != 0;
        case BYM_MENU_THEATRE: return (f.enabled & BYM_E_THEATRE) != 0;
        case BYM_MENU_NOW_PLAYING: return (f.enabled & BYM_E_NOW_PLAYING) != 0;
        case BYM_MENU_QUEUE: return (f.enabled & BYM_E_QUEUE) != 0;
        case BYM_MENU_LYRICS: return (f.enabled & BYM_E_LYRICS) != 0;
        case BYM_MENU_CAPTIONS: return (f.enabled & BYM_E_CAPTIONS) != 0;
        case BYM_MENU_PIP: return (f.enabled & BYM_E_PIP) != 0;
        case BYM_MENU_PLAY_PAUSE: return (f.enabled & BYM_E_PLAY) != 0;
        case BYM_MENU_NEXT: return (f.enabled & BYM_E_NEXT) != 0;
        case BYM_MENU_PREV: return (f.enabled & BYM_E_PREV) != 0;
        case BYM_MENU_SEEK_BACK:
        case BYM_MENU_SEEK_FWD: return (f.enabled & BYM_E_SEEK) != 0;
        case BYM_MENU_SPEED: return (f.enabled & BYM_E_SPEED) != 0;
        case BYM_MENU_QUALITY: return (f.enabled & BYM_E_QUALITY) != 0;
        case BYM_MENU_AUTOPLAY: return (f.enabled & BYM_E_AUTOPLAY) != 0;
        case BYM_MENU_VIDEO_MUSIC: return (f.enabled & BYM_E_VIDEO_MUSIC) != 0;
        case BYM_MENU_LIKE: return (f.enabled & BYM_E_LIKE) != 0;
        case BYM_MENU_SUBSCRIBE: return (f.enabled & BYM_E_SUBSCRIBE) != 0;
        case BYM_MENU_ADD_QUEUE: return (f.enabled & BYM_E_ADD_QUEUE) != 0;
        case BYM_MENU_BACK: return (f.enabled & BYM_E_BACK) != 0;
        case BYM_MENU_FORWARD: return (f.enabled & BYM_E_FORWARD) != 0;
        default: return YES;
    }
}

static BOOL check_state(uint32_t kind, uint32_t arg, BymMenuFacts f) {
    switch (kind) {
        case BYM_MENU_THEATRE: return (f.checked & BYM_C_THEATRE) != 0;
        case BYM_MENU_NOW_PLAYING: return (f.checked & BYM_C_NOW_PLAYING) != 0;
        case BYM_MENU_QUEUE: return (f.checked & BYM_C_QUEUE) != 0;
        case BYM_MENU_LYRICS: return (f.checked & BYM_C_LYRICS) != 0;
        case BYM_MENU_CAPTIONS: return (f.checked & BYM_C_CAPTIONS) != 0;
        case BYM_MENU_PIP: return (f.checked & BYM_C_PIP) != 0;
        case BYM_MENU_MUTE: return (f.checked & BYM_C_MUTE) != 0;
        case BYM_MENU_LOOP: return (f.checked & BYM_C_LOOP) != 0;
        case BYM_MENU_AUTOPLAY: return (f.checked & BYM_C_AUTOPLAY) != 0;
        case BYM_MENU_VIDEO_MUSIC: return (f.checked & BYM_C_VIDEO_MUSIC) != 0;
        case BYM_MENU_LIKE: return (f.checked & BYM_C_LIKE) != 0;
        case BYM_MENU_SUBSCRIBE: return (f.checked & BYM_C_SUBSCRIBE) != 0;
        case BYM_MENU_SAVE_SEARCH: return (f.checked & BYM_C_SAVE_SEARCH) != 0;
        case BYM_MENU_SPEED: return f.speed == arg;
        case BYM_MENU_QUALITY: return f.quality == arg;
        default: return NO;
    }
}

@interface BymMenuTarget : NSObject <NSMenuItemValidation>
- (void)onMenuItem:(id)sender;
- (void)onOpenGitHub:(id)sender;
@end

@implementation BymMenuTarget
- (void)onMenuItem:(id)sender {
    NSMenuItem *item = (NSMenuItem *)sender;
    uint32_t kind = (uint32_t)item.tag;
    uint32_t arg = 0;
    if ([item.representedObject isKindOfClass:[NSNumber class]]) {
        arg = [(NSNumber *)item.representedObject unsignedIntValue];
    }
    push_order(kind, arg);
}

- (void)onOpenGitHub:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"https://github.com/dansailer/bloodytube"];
    if (url) [[NSWorkspace sharedWorkspace] openURL:url];
}

- (BOOL)validateMenuItem:(NSMenuItem *)item {
    if (item.action == @selector(onOpenGitHub:)) return YES;
    uint32_t kind = (uint32_t)item.tag;
    uint32_t arg = 0;
    if ([item.representedObject isKindOfClass:[NSNumber class]]) {
        arg = [(NSNumber *)item.representedObject unsignedIntValue];
    }
    pthread_mutex_lock(&desk.lock);
    BymMenuFacts f = desk.facts;
    pthread_mutex_unlock(&desk.lock);
    item.state = check_state(kind, arg, f) ? NSControlStateValueOn : NSControlStateValueOff;
    return check_enabled(kind, f);
}
@end

static BymMenuTarget *menu_target;
static NSMenuItem *account_item;
static NSMenuItem *switch_side_item;
static NSMenuItem *play_pause_item;
static NSMenuItem *like_item;
static NSMenuItem *subscribe_item;
static NSMenuItem *liked_go_item;
static NSMenu *quality_submenu;
static id fs_enter_obs;
static id fs_exit_obs;
static BOOL installed;

static NSMenuItem *make_item(NSString *title, NSString *key, NSEventModifierFlags mods, uint32_t kind, uint32_t arg) {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:@selector(onMenuItem:) keyEquivalent:key];
    item.target = menu_target;
    item.tag = (NSInteger)kind;
    if (arg != 0 || kind == BYM_MENU_QUALITY) item.representedObject = @(arg);
    if (mods != 0) item.keyEquivalentModifierMask = mods;
    return item;
}

static NSMenu *find_submenu(NSMenu *bar, NSString *title) {
    for (NSMenuItem *top in bar.itemArray) {
        if (top.submenu && [top.submenu.title isEqualToString:title]) return top.submenu;
    }
    return nil;
}

static NSInteger find_submenu_index(NSMenu *bar, NSString *title) {
    NSArray<NSMenuItem *> *items = bar.itemArray;
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
        if (items[(NSUInteger)i].submenu && [items[(NSUInteger)i].submenu.title isEqualToString:title]) return i;
    }
    return -1;
}

static NSMenu *build_file_menu(void) {
    NSMenu *m = [[NSMenu alloc] initWithTitle:@"File"];
    [m addItem:make_item(@"Download", @"", 0, BYM_MENU_DOWNLOAD, 0)];
    [m addItem:make_item(@"Download This Page", @"", 0, BYM_MENU_DOWNLOAD_PAGE, 0)];
    [m addItem:[NSMenuItem separatorItem]];
    [m addItem:make_item(@"Show Downloads", @"3", NSEventModifierFlagCommand, BYM_MENU_SHOW_DOWNLOADS, 0)];
    [m addItem:[NSMenuItem separatorItem]];
    [m addItem:make_item(@"Open in Browser", @"O", NSEventModifierFlagCommand | NSEventModifierFlagShift, BYM_MENU_OPEN_BROWSER, 0)];
    [m addItem:make_item(@"Open in Browser at Current Time", @"", 0, BYM_MENU_OPEN_BROWSER_AT_TIME, 0)];
    return m;
}

static NSMenu *build_playback_menu(void) {
    NSMenu *m = [[NSMenu alloc] initWithTitle:@"Playback"];
    play_pause_item = make_item(@"Play", @"", 0, BYM_MENU_PLAY_PAUSE, 0);
    [m addItem:play_pause_item];
    [m addItem:make_item(@"Next", @"", 0, BYM_MENU_NEXT, 0)];
    [m addItem:make_item(@"Previous", @"", 0, BYM_MENU_PREV, 0)];
    [m addItem:[NSMenuItem separatorItem]];
    [m addItem:make_item(@"Seek Backward", @"", 0, BYM_MENU_SEEK_BACK, 0)];
    [m addItem:make_item(@"Seek Forward", @"", 0, BYM_MENU_SEEK_FWD, 0)];
    [m addItem:[NSMenuItem separatorItem]];
    [m addItem:make_item(@"Volume Up", @"", 0, BYM_MENU_VOL_UP, 0)];
    [m addItem:make_item(@"Volume Down", @"", 0, BYM_MENU_VOL_DOWN, 0)];
    [m addItem:make_item(@"Mute", @"", 0, BYM_MENU_MUTE, 0)];
    [m addItem:[NSMenuItem separatorItem]];

    NSMenuItem *speed_top = [[NSMenuItem alloc] initWithTitle:@"Playback Speed" action:nil keyEquivalent:@""];
    NSMenu *speed_menu = [[NSMenu alloc] initWithTitle:@"Playback Speed"];
    for (size_t i = 0; i < sizeof(kSpeeds) / sizeof(kSpeeds[0]); i++) {
        uint32_t sp = kSpeeds[i];
        NSString *lbl = sp == 100 ? @"Normal" : [NSString stringWithFormat:@"%g×", sp / 100.0];
        [speed_menu addItem:make_item(lbl, @"", 0, BYM_MENU_SPEED, sp)];
    }
    speed_top.submenu = speed_menu;
    [m addItem:speed_top];

    NSMenuItem *qual_top = [[NSMenuItem alloc] initWithTitle:@"Quality" action:nil keyEquivalent:@""];
    quality_submenu = [[NSMenu alloc] initWithTitle:@"Quality"];
    [quality_submenu addItem:make_item(@"Auto", @"", 0, BYM_MENU_QUALITY, 0)];
    for (size_t i = 0; i < sizeof(kHeights) / sizeof(kHeights[0]); i++) {
        uint32_t h = kHeights[i];
        [quality_submenu addItem:make_item([NSString stringWithFormat:@"%up", h], @"", 0, BYM_MENU_QUALITY, h)];
    }
    qual_top.submenu = quality_submenu;
    [m addItem:qual_top];

    [m addItem:[NSMenuItem separatorItem]];
    [m addItem:make_item(@"Loop", @"", 0, BYM_MENU_LOOP, 0)];
    [m addItem:make_item(@"Autoplay", @"", 0, BYM_MENU_AUTOPLAY, 0)];
    [m addItem:make_item(@"Video on Music", @"", 0, BYM_MENU_VIDEO_MUSIC, 0)];
    [m addItem:[NSMenuItem separatorItem]];
    like_item = make_item(@"Like", @"", 0, BYM_MENU_LIKE, 0);
    [m addItem:like_item];
    subscribe_item = make_item(@"Subscribe", @"", 0, BYM_MENU_SUBSCRIBE, 0);
    [m addItem:subscribe_item];
    [m addItem:make_item(@"Add to Queue", @"", 0, BYM_MENU_ADD_QUEUE, 0)];
    return m;
}

static NSMenu *build_go_menu(void) {
    NSMenu *m = [[NSMenu alloc] initWithTitle:@"Go"];
    [m addItem:make_item(@"Back", @"[", NSEventModifierFlagCommand, BYM_MENU_BACK, 0)];
    [m addItem:make_item(@"Forward", @"]", NSEventModifierFlagCommand, BYM_MENU_FORWARD, 0)];
    [m addItem:[NSMenuItem separatorItem]];
    [m addItem:make_item(@"Home", @"1", NSEventModifierFlagCommand, BYM_MENU_HOME, 0)];
    [m addItem:make_item(@"Subscriptions", @"", 0, BYM_MENU_SUBSCRIPTIONS, 0)];
    [m addItem:make_item(@"History", @"", 0, BYM_MENU_HISTORY, 0)];
    liked_go_item = make_item(@"Liked Videos", @"", 0, BYM_MENU_LIKED, 0);
    [m addItem:liked_go_item];
    [m addItem:make_item(@"Downloads", @"3", NSEventModifierFlagCommand, BYM_MENU_SHOW_DOWNLOADS, 0)];
    [m addItem:[NSMenuItem separatorItem]];
    [m addItem:make_item(@"Search", @"l", NSEventModifierFlagCommand, BYM_MENU_SEARCH, 0)];
    return m;
}

static void install_menus(void) {
    if (installed || !NSApp || !NSApp.mainMenu) return;
    NSMenu *bar = NSApp.mainMenu;
    menu_target = [BymMenuTarget new];

    NSMenu *app_menu = bar.itemArray.count > 0 ? bar.itemArray[0].submenu : nil;
    if (app_menu) {
        NSInteger at = 0;
        NSMenuItem *about = [[NSMenuItem alloc] initWithTitle:@"About BloodyTube" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
        about.target = NSApp;
        [app_menu insertItem:about atIndex:at++];
        [app_menu insertItem:[NSMenuItem separatorItem] atIndex:at++];
        [app_menu insertItem:make_item(@"Settings…", @",", NSEventModifierFlagCommand, BYM_MENU_SETTINGS, 0) atIndex:at++];
        account_item = make_item(@"Sign In…", @"", 0, BYM_MENU_ACCOUNT, 0);
        [app_menu insertItem:account_item atIndex:at++];
        [app_menu insertItem:[NSMenuItem separatorItem] atIndex:at++];
    }

    if (!find_submenu(bar, @"File")) {
        NSMenuItem *file_top = [[NSMenuItem alloc] initWithTitle:@"File" action:nil keyEquivalent:@""];
        file_top.submenu = build_file_menu();
        NSInteger idx = bar.itemArray.count > 0 ? 1 : 0;
        [bar insertItem:file_top atIndex:idx];
    }

    NSMenu *edit_menu = find_submenu(bar, @"Edit");
    if (edit_menu) {
        [edit_menu addItem:[NSMenuItem separatorItem]];
        [edit_menu addItem:make_item(@"Copy Video Link", @"C", NSEventModifierFlagCommand | NSEventModifierFlagShift, BYM_MENU_COPY_LINK, 0)];
        [edit_menu addItem:make_item(@"Save Search", @"s", NSEventModifierFlagCommand | NSEventModifierFlagOption, BYM_MENU_SAVE_SEARCH, 0)];
    }

    NSMenu *view_menu = find_submenu(bar, @"View");
    if (view_menu) {
        [view_menu addItem:[NSMenuItem separatorItem]];
        [view_menu addItem:make_item(@"Reload", @"r", NSEventModifierFlagCommand, BYM_MENU_RELOAD, 0)];
        [view_menu addItem:[NSMenuItem separatorItem]];
        [view_menu addItem:make_item(@"Toggle Sidebar", @"", 0, BYM_MENU_SIDEBAR, 0)];
        [view_menu addItem:make_item(@"Theatre Mode", @"", 0, BYM_MENU_THEATRE, 0)];
        [view_menu addItem:[NSMenuItem separatorItem]];
        switch_side_item = make_item(@"Switch to Music", @"", 0, BYM_MENU_SWITCH_SIDE, 0);
        [view_menu addItem:switch_side_item];
        [view_menu addItem:[NSMenuItem separatorItem]];
        [view_menu addItem:make_item(@"Now Playing", @"", 0, BYM_MENU_NOW_PLAYING, 0)];
        [view_menu addItem:make_item(@"Queue", @"", 0, BYM_MENU_QUEUE, 0)];
        [view_menu addItem:make_item(@"Lyrics", @"", 0, BYM_MENU_LYRICS, 0)];
        [view_menu addItem:make_item(@"Captions", @"", 0, BYM_MENU_CAPTIONS, 0)];
        [view_menu addItem:make_item(@"Picture in Picture", @"", 0, BYM_MENU_PIP, 0)];
    }

    NSInteger win_idx = find_submenu_index(bar, @"Window");
    NSInteger insert_at = win_idx >= 0 ? win_idx : (NSInteger)bar.itemArray.count;
    if (!find_submenu(bar, @"Playback")) {
        NSMenuItem *pb_top = [[NSMenuItem alloc] initWithTitle:@"Playback" action:nil keyEquivalent:@""];
        pb_top.submenu = build_playback_menu();
        [bar insertItem:pb_top atIndex:insert_at++];
    }
    if (!find_submenu(bar, @"Go")) {
        NSMenuItem *go_top = [[NSMenuItem alloc] initWithTitle:@"Go" action:nil keyEquivalent:@""];
        go_top.submenu = build_go_menu();
        [bar insertItem:go_top atIndex:insert_at++];
    }

    NSMenu *win_menu = find_submenu(bar, @"Window");
    if (win_menu) {
        [win_menu addItem:[NSMenuItem separatorItem]];
        NSMenuItem *front = [[NSMenuItem alloc] initWithTitle:@"Bring All to Front" action:@selector(arrangeInFront:) keyEquivalent:@""];
        front.target = NSApp;
        [win_menu addItem:front];
    }

    if (!find_submenu(bar, @"Help")) {
        NSMenuItem *help_top = [[NSMenuItem alloc] initWithTitle:@"Help" action:nil keyEquivalent:@""];
        NSMenu *help_menu = [[NSMenu alloc] initWithTitle:@"Help"];
        [help_menu addItem:make_item(@"Keyboard Shortcuts", @"", 0, BYM_MENU_HELP_KEYS, 0)];
        NSMenuItem *gh = [[NSMenuItem alloc] initWithTitle:@"BloodyTube on GitHub" action:@selector(onOpenGitHub:) keyEquivalent:@""];
        gh.target = menu_target;
        [help_menu addItem:gh];
        [help_menu addItem:make_item(@"Licenses", @"", 0, BYM_MENU_HELP_LICENSES, 0)];
        help_top.submenu = help_menu;
        [bar addItem:help_top];
        [NSApp setHelpMenu:help_menu];
    }

    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    fs_enter_obs = [nc addObserverForName:NSWindowDidEnterFullScreenNotification
                                   object:nil
                                    queue:NSOperationQueue.mainQueue
                               usingBlock:^(NSNotification *note) {
                                   NSWindow *w = (NSWindow *)note.object;
                                   if (w && (w.styleMask & NSWindowStyleMaskTitled)) push_order(BYM_MENU_FS_ENTER, 0);
                               }];
    fs_exit_obs = [nc addObserverForName:NSWindowDidExitFullScreenNotification
                                  object:nil
                                   queue:NSOperationQueue.mainQueue
                              usingBlock:^(NSNotification *note) {
                                  NSWindow *w = (NSWindow *)note.object;
                                  if (w && (w.styleMask & NSWindowStyleMaskTitled)) push_order(BYM_MENU_FS_EXIT, 0);
                              }];

    installed = YES;
}

int32_t bym_menu_open(int32_t wake_fd) {
    pthread_mutex_lock(&desk.lock);
    desk.wake_fd = wake_fd;
    desk.count = 0;
    pthread_mutex_unlock(&desk.lock);
    return 1;
}

void bym_menu_close(void) {
    pthread_mutex_lock(&desk.lock);
    desk.wake_fd = -1;
    desk.count = 0;
    pthread_mutex_unlock(&desk.lock);
    @autoreleasepool {
        NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
        if (fs_enter_obs) { [nc removeObserver:fs_enter_obs]; fs_enter_obs = nil; }
        if (fs_exit_obs) { [nc removeObserver:fs_exit_obs]; fs_exit_obs = nil; }
    }
}

void bym_menu_sync(const BymMenuFacts *facts) {
    if (!facts) return;
    pthread_mutex_lock(&desk.lock);
    desk.facts = *facts;
    pthread_mutex_unlock(&desk.lock);
    @autoreleasepool {
        install_menus();
        if (!installed) return;
        if (account_item) {
            if (facts->account == BYM_ACC_OFF) {
                account_item.hidden = YES;
            } else {
                account_item.hidden = NO;
                if (facts->account == BYM_ACC_IN) account_item.title = @"Sign Out";
                else if (facts->account == BYM_ACC_WAITING) account_item.title = @"Signing In…";
                else account_item.title = @"Sign In…";
            }
        }
        BOOL on_tube = (facts->flags & BYM_F_TUBE) != 0;
        if (switch_side_item) switch_side_item.title = on_tube ? @"Switch to Music" : @"Switch to YouTube";
        if (play_pause_item) play_pause_item.title = (facts->flags & BYM_F_PLAYING) ? @"Pause" : @"Play";
        if (like_item) like_item.title = (facts->flags & BYM_F_LIKED) ? @"Unlike" : @"Like";
        if (subscribe_item) subscribe_item.title = (facts->flags & BYM_F_SUBSCRIBED) ? @"Unsubscribe" : @"Subscribe";
        if (liked_go_item) liked_go_item.title = on_tube ? @"Liked Videos" : @"Liked Songs";
        if (quality_submenu) {
            NSArray<NSMenuItem *> *qitems = quality_submenu.itemArray;
            for (size_t i = 0; i < sizeof(kHeights) / sizeof(kHeights[0]); i++) {
                NSUInteger idx = i + 1;
                if (idx < qitems.count) {
                    qitems[idx].hidden = (facts->heights_mask & (1u << i)) == 0;
                }
            }
        }
    }
}

void bym_menu_open_url(const uint8_t *url, size_t len) {
    if (!url || len <= 8 || len >= 512) return;
    if (memcmp(url, "https://", 8) != 0) return;
    NSString *s = [[NSString alloc] initWithBytes:url length:len encoding:NSUTF8StringEncoding];
    if (!s) return;
    NSURL *u = [NSURL URLWithString:s];
    if (!u || ![u.scheme isEqualToString:@"https"]) return;
    if ([NSThread isMainThread]) {
        [[NSWorkspace sharedWorkspace] openURL:u];
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSWorkspace sharedWorkspace] openURL:u];
        });
    }
}

int32_t bym_menu_take(BymMenuOrder *out) {
    pthread_mutex_lock(&desk.lock);
    BOOL any = desk.count > 0;
    if (any && out) {
        *out = desk.orders[0];
        memmove(desk.orders, desk.orders + 1, --desk.count * sizeof(BymMenuOrder));
    }
    pthread_mutex_unlock(&desk.lock);
    return any ? 1 : 0;
}
