#include "menus.h"

int32_t bym_menu_open(int32_t wake_fd) {
    (void)wake_fd;
    return 0;
}

void bym_menu_close(void) {}

void bym_menu_sync(const BymMenuFacts *facts) {
    (void)facts;
}

int32_t bym_menu_take(BymMenuOrder *out) {
    (void)out;
    return 0;
}
