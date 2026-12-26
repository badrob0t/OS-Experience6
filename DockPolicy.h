#pragma once
typedef enum { OSEOriginal, OSEOverview, OSEHidden, OSERevealed, OSEFullScreen } OSEDockMode;
static inline OSEDockMode OSEMode(int enabled,int overview,int desktop,int revealed) {
    if(!enabled) return OSEOriginal;
    if(overview) return OSEOverview;
    if(!desktop) return OSEFullScreen;
    return revealed ? OSERevealed : OSEHidden;
}
static inline int OSEUp(float x,float y) { return y <= -26 && -y > (x < 0 ? -x : x); }

#include <math.h>
// A rotating corner never reaches beyond half the display diagonal.
static inline float OSEDockTop(float w,float h,float dock,int visible,int rotating) {
    if (visible) return h-dock;
    if (rotating) return ceilf((h+hypotf(w,h))/2)+32;
    return h+6;
}
