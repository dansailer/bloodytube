#include "menus.h"
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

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

void bym_menu_open_url(const uint8_t *url, size_t len) {
    if (!url || len <= 8 || len >= 512) return;
    if (memcmp(url, "https://", 8) != 0) return;
    char buf[512];
    for (size_t i = 0; i < len; i++) {
        if (url[i] < 0x20 || url[i] == 0x7f) return;
        buf[i] = (char)url[i];
    }
    buf[len] = '\0';
    pid_t p = fork();
    if (p < 0) return;
    if (p == 0) {
        pid_t g = fork();
        if (g == 0) {
            char *argv[] = { "xdg-open", buf, NULL };
            execvp("xdg-open", argv);
            _exit(127);
        }
        _exit(0);
    }
    int status = 0;
    (void)waitpid(p, &status, 0);
}
