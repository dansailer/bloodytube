#ifndef BLOODYTUBE_MENUS_H
#define BLOODYTUBE_MENUS_H

#include <stddef.h>
#include <stdint.h>

enum {
    BYM_MENU_NONE = 0,
    BYM_MENU_SETTINGS = 1,
    BYM_MENU_ACCOUNT = 2,
    BYM_MENU_HELP_KEYS = 3,
    BYM_MENU_HELP_LICENSES = 4,
    BYM_MENU_DOWNLOAD = 5,
    BYM_MENU_DOWNLOAD_PAGE = 6,
    BYM_MENU_SHOW_DOWNLOADS = 7,
    BYM_MENU_COPY_LINK = 8,
    BYM_MENU_SIDEBAR = 9,
    BYM_MENU_THEATRE = 10,
    BYM_MENU_SWITCH_SIDE = 11,
    BYM_MENU_NOW_PLAYING = 12,
    BYM_MENU_QUEUE = 13,
    BYM_MENU_LYRICS = 14,
    BYM_MENU_CAPTIONS = 15,
    BYM_MENU_PIP = 16,
    BYM_MENU_PLAY_PAUSE = 17,
    BYM_MENU_NEXT = 18,
    BYM_MENU_PREV = 19,
    BYM_MENU_SEEK_BACK = 20,
    BYM_MENU_SEEK_FWD = 21,
    BYM_MENU_VOL_UP = 22,
    BYM_MENU_VOL_DOWN = 23,
    BYM_MENU_MUTE = 24,
    BYM_MENU_SPEED = 25,
    BYM_MENU_QUALITY = 26,
    BYM_MENU_LOOP = 27,
    BYM_MENU_AUTOPLAY = 28,
    BYM_MENU_VIDEO_MUSIC = 29,
    BYM_MENU_LIKE = 30,
    BYM_MENU_SUBSCRIBE = 31,
    BYM_MENU_ADD_QUEUE = 32,
    BYM_MENU_BACK = 33,
    BYM_MENU_FORWARD = 34,
    BYM_MENU_HOME = 35,
    BYM_MENU_SUBSCRIPTIONS = 36,
    BYM_MENU_HISTORY = 37,
    BYM_MENU_LIKED = 38,
    BYM_MENU_SEARCH = 39,
    BYM_MENU_FS_ENTER = 40,
    BYM_MENU_FS_EXIT = 41,
    BYM_MENU_SAVE_SEARCH = 42,
    BYM_MENU_OPEN_BROWSER = 43,
    BYM_MENU_OPEN_BROWSER_AT_TIME = 44,
    BYM_MENU_RELOAD = 45
};

enum {
    BYM_ACC_OFF = 0,
    BYM_ACC_OUT = 1,
    BYM_ACC_WAITING = 2,
    BYM_ACC_IN = 3
};

enum {
    BYM_F_TUBE = 1u << 0,
    BYM_F_PLAYING = 1u << 1,
    BYM_F_LIKED = 1u << 2,
    BYM_F_SUBSCRIBED = 1u << 3
};

enum {
    BYM_E_DOWNLOAD = 1u << 0,
    BYM_E_DOWNLOAD_PAGE = 1u << 1,
    BYM_E_COPY_LINK = 1u << 2,
    BYM_E_THEATRE = 1u << 3,
    BYM_E_NOW_PLAYING = 1u << 4,
    BYM_E_QUEUE = 1u << 5,
    BYM_E_LYRICS = 1u << 6,
    BYM_E_CAPTIONS = 1u << 7,
    BYM_E_PIP = 1u << 8,
    BYM_E_PLAY = 1u << 9,
    BYM_E_NEXT = 1u << 10,
    BYM_E_PREV = 1u << 11,
    BYM_E_SEEK = 1u << 12,
    BYM_E_SPEED = 1u << 13,
    BYM_E_QUALITY = 1u << 14,
    BYM_E_AUTOPLAY = 1u << 15,
    BYM_E_VIDEO_MUSIC = 1u << 16,
    BYM_E_LIKE = 1u << 17,
    BYM_E_SUBSCRIBE = 1u << 18,
    BYM_E_ADD_QUEUE = 1u << 19,
    BYM_E_BACK = 1u << 20,
    BYM_E_FORWARD = 1u << 21,
    BYM_E_SAVE_SEARCH = 1u << 22,
    BYM_E_OPEN_BROWSER = 1u << 23,
    BYM_E_OPEN_BROWSER_TIME = 1u << 24,
    BYM_E_RELOAD = 1u << 25
};

enum {
    BYM_C_THEATRE = 1u << 0,
    BYM_C_NOW_PLAYING = 1u << 1,
    BYM_C_QUEUE = 1u << 2,
    BYM_C_LYRICS = 1u << 3,
    BYM_C_CAPTIONS = 1u << 4,
    BYM_C_PIP = 1u << 5,
    BYM_C_MUTE = 1u << 6,
    BYM_C_LOOP = 1u << 7,
    BYM_C_AUTOPLAY = 1u << 8,
    BYM_C_VIDEO_MUSIC = 1u << 9,
    BYM_C_LIKE = 1u << 10,
    BYM_C_SUBSCRIBE = 1u << 11,
    BYM_C_SAVE_SEARCH = 1u << 12
};

typedef struct {
    uint32_t account;
    uint32_t flags;
    uint32_t enabled;
    uint32_t checked;
    uint32_t speed;
    uint32_t quality;
    uint32_t heights_mask;
} BymMenuFacts;

typedef struct {
    uint32_t kind;
    uint32_t arg;
} BymMenuOrder;

int32_t bym_menu_open(int32_t wake_fd);
void bym_menu_close(void);
void bym_menu_sync(const BymMenuFacts *facts);
int32_t bym_menu_take(BymMenuOrder *out);
void bym_menu_open_url(const uint8_t *url, size_t len);

#endif
