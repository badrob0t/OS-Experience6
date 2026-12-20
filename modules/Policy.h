#pragma once
#include <math.h>
typedef struct {float x,y; int armed, fired;} OSEEdge;
static inline int edgeStep(OSEEdge *g,int count,int fingers,int start,float x,float y,float width,int left,int margin){
    if(count != fingers || width<500 || !isfinite(x) || !isfinite(y)){
        *g=(OSEEdge){0}; return 0;
    }
    if(start){
        *g=(OSEEdge){x,y,left ? x<=margin : x>=width-margin,0};
        return 0;
    }
    float dx=(x-g->x)*(left?1:-1),dy=fabsf(y-g->y);
    if(dy>42 || dx< -12) g->armed=0;
    if(!g->armed || g->fired || dx<44 || dx<dy*1.5f)return 0;
    g->fired=1;
    return 1;
}
static inline float sideX(float width,float panel,int left){
    return left ? 0 : width-panel;
}

typedef struct { float x, y, width, height, desktop; } OSEGeometry;
static inline OSEGeometry sideLayout(float width,float height,float panel,int left,float progress){
    float t=fmaxf(0,fminf(1,progress));
    float shift=panel*t*(left?1:-1);
    return (OSEGeometry){(left?-panel:width)+shift,0,panel,height,shift};
}
static inline float sideProgress(float y,float bottom,float hidden){
    if(!isfinite(y) || !(bottom>hidden))return 1;
    return fmaxf(0,fminf(1,(y-hidden)/(bottom-hidden)));
}

// Distances are in the notification list's coordinate system, after rotation.
static inline int closeSwipe(float dx,float dy,int left){
    float outward=left?-dx:dx;
    return isfinite(dx) && isfinite(dy) && outward>=20 && outward>1.25f*fabsf(dy);
}
