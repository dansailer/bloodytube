#ifndef BLOODYTUBE_DISPLAY_AWAKE_H
#define BLOODYTUBE_DISPLAY_AWAKE_H

#include <stdint.h>

int32_t bym_awake_windows(void);
void bym_awake_open(int32_t wake_fd);
void bym_awake_set(int32_t on);
void bym_awake_close(void);

#endif
