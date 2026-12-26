#pragma once
#include <math.h>

static inline int OSEUpward(float dx, float dy) {
    return -dy > 1.4f * fabsf(dx);
}

static inline int OSECloseThumbnail(float dx, float dy, float vy) {
    if (!OSEUpward(dx,dy) || vy > 80) return 0;
    return dy <= -42 || (dy <= -20 && vy <= -350);
}
