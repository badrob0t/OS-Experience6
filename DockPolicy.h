#pragma once
typedef enum { OSEOriginal, OSEOverview, OSEHidden, OSERevealed, OSEFullScreen } OSEDockMode;
static inline OSEDockMode OSEMode(int enabled,int overview,int desktop,int revealed) {
    if(!enabled) return OSEOriginal;
    if(overview) return OSEOverview;
    if(!desktop) return OSEFullScreen;
    return revealed ? OSERevealed : OSEHidden;
}
static inline int OSEUp(float x,float y) { return y <= -26 && -y > (x < 0 ? -x : x); }
