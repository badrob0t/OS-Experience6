#pragma once
#include <math.h>

static inline int OSEUpward(float dx, float dy) {
    return -dy > 1.4f * fabsf(dx);
}

// A slow drag may be aimed at another desktop. Reserve it for moving windows.
static inline int OSECloseSwipe(float dx, float dy, float vy, int window, int dropTarget) {
    if (dropTarget || !OSEUpward(dx,dy) || vy > 80) return 0;
    if (window) return dy <= -56 && vy <= -500;
    return dy <= -42 || (dy <= -20 && vy <= -350);
}
