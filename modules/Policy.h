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
