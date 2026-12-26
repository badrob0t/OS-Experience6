#include "DockPolicy.h"
#include <assert.h>
int main(void){
 for(int i=0;i<16;i++){
  int a=i&1,o=i&2,d=i&4,r=i&8;
  OSEDockMode m=OSEMode(a,o,d,r);
  assert((m==OSEHidden)==!!(a&&!o&&d&&!r));
  assert((m==OSERevealed)==!!(a&&!o&&d&&r));
  assert((m==OSEFullScreen)==!!(a&&!o&&!d));
  assert((m==OSEOriginal)==!a);
  assert((m==OSEOverview)==!!(a&&o));
 }
 for(int h=768;h<=1024;h+=256){
    int w=1792-h;
    assert(OSEDockTop(w,h,96,1,1)==h-96);
    assert(OSEDockTop(w,h,96,0,0)==h+6);
    for(int i=0;i<=180;i++){
        double theta=i*3.141592653589793/180;
        assert(OSEDockTop(w,h,96,0,1)>h/2+(fabs(w*sin(theta))+fabs(h*cos(theta)))/2);
    }
 }
 assert(OSEUp(0,-26)&&OSEUp(-9,-30)&&OSEUp(9,-30));
 assert(!OSEUp(0,-25)&&!OSEUp(0,90)&&!OSEUp(35,-30)&&!OSEUp(-35,-30));
}
