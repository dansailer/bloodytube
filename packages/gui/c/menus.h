#ifndef BLOODYTUBE_MENUS_H
#define BLOODYTUBE_MENUS_H

#include <stdint.h>

enum {
    BYM_MENU_NONE = 0,
    BYM_MENU_SETTINGS = 1,
    BYM_MENU_ACCOUNT = 2,
    BYM_MENU_HELP_KEYS = 3,
    BYM_MENU_HELP_LICENSES = 4
};

enum {
    BYM_ACC_OFF = 0,
    BYM_ACC_OUT = 1,
    BYM_ACC_WAITING = 2,
    BYM_ACC_IN = 3
};

typedef struct {
    uint32_t account;
} BymMenuFacts;

typedef struct {
    uint32_t kind;
    uint32_t arg;
} BymMenuOrder;

int32_t bym_menu_open(int32_t wake_fd);
void bym_menu_close(void);
void bym_menu_sync(const BymMenuFacts *facts);
int32_t bym_menu_take(BymMenuOrder *out);

#endif
