#include "menus.h"
#import <Cocoa/Cocoa.h>
#include <pthread.h>
#include <unistd.h>

enum { MENU_ORDERS_KEPT = 32 };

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
    pthread_mutex_lock(&desk.lock);
    BymMenuFacts f = desk.facts;
    pthread_mutex_unlock(&desk.lock);
    if (kind == BYM_MENU_ACCOUNT) return f.account == BYM_ACC_OUT || f.account == BYM_ACC_IN;
    return YES;
}
@end

static BymMenuTarget *menu_target;
static NSMenuItem *account_item;
static BOOL installed;

static NSMenuItem *make_item(NSString *title, NSString *key, NSEventModifierFlags mods, uint32_t kind, uint32_t arg) {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:@selector(onMenuItem:) keyEquivalent:key];
    item.target = menu_target;
    item.tag = (NSInteger)kind;
    if (arg != 0) item.representedObject = @(arg);
    if (mods != 0) item.keyEquivalentModifierMask = mods;
    return item;
}

static NSMenu *find_submenu(NSMenu *bar, NSString *title) {
    for (NSMenuItem *top in bar.itemArray) {
        if (top.submenu && [top.submenu.title isEqualToString:title]) return top.submenu;
    }
    return nil;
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
