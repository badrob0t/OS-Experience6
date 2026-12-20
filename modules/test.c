#include "Policy.h"
#include <assert.h>
int main(void){
 for(int w=768;w<=1024;w+=256)for(int left=0;left<2;left++)for(int n=1;n<=2;n++){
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
    assert(sideX(w,360,left)==(left?0:w-360));
 }
}
