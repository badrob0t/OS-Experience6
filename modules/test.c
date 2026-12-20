#include "Policy.h"
#include <assert.h>
int main(void){
 for(int w=768;w<=1024;w+=256)for(int left=0;left<2;left++)for(int n=1;n<=2;n++){
    int sign=left?-1:1;
    assert(closeSwipe(sign*50,5,left));
    assert(closeSwipe(sign*20,4,left));
    assert(!closeSwipe(sign*19,0,left));
    assert(!closeSwipe(sign*60,-90,left));
    assert(!closeSwipe(-sign*70,0,left));
    assert(!closeSwipe(0,-120,left));
    assert(!closeSwipe(NAN,0,left));
    float h=1792-w;
    assert(sideProgress(h,h,-37)==1);
    assert(sideProgress(-37,h,-37)==0);
    assert(sideProgress(h+20,h,-37)==1);
    assert(sideProgress((h-37)/2,h,-37)==0.5f);
    OSEEdge g={0};int x=left?10:w-10,dx=left?55:-55;
    assert(!edgeStep(&g,n,n,1,x,200,w,left,32));
    assert(!edgeStep(&g,n,n,0,x+dx/2,200,w,left,32));
    assert(edgeStep(&g,n,n,0,x+dx,200,w,left,32));
    assert(!edgeStep(&g,n,n,0,x+dx*2,200,w,left,32));
    edgeStep(&g,n,n,1,x,200,w,left,32);
    assert(!edgeStep(&g,n,n,0,x+dx,270,w,left,32));
    edgeStep(&g,n,n,1,w/2,200,w,left,32);
    assert(!edgeStep(&g,n,n,0,w/2+dx,200,w,left,32));
    edgeStep(&g,n,n,1,x,200,w,left,32);
    assert(!edgeStep(&g,4,n,0,x+dx,200,w,left,32));
    assert(!edgeStep(&g,n,n,0,x+dx,200,w,left,32));
    for(int i=-1;i<=101;i++){
        float progress=i/100.f;
        OSEGeometry r=sideLayout(w,1792-w,480,left,progress);
        assert(r.height==1792-w && r.y==0);
        assert(fabsf((left?r.x+r.width:r.x-w)-r.desktop)<0.001f);
        if(i<=0)assert(r.desktop==0 && r.x==(left?-480:w));
        if(i>=100)assert(r.x==(left?0:w-480));
    }
    assert(sideX(w,360,left)==(left?0:w-360));
 }
}
