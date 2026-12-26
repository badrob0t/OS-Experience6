#include "../OverviewPolicy.h"
#include <assert.h>
int main(void) {
    assert(OSECloseSwipe(2,-48,0,0,0));
    assert(OSECloseSwipe(-3,-24,-500,0,0));
    assert(!OSECloseSwipe(5,-9,-700,0,0));
    assert(!OSECloseSwipe(88,-70,-900,0,0));
    assert(!OSECloseSwipe(0,65,700,0,0));
    assert(!OSECloseSwipe(0,-52,130,0,0));
    assert(OSECloseSwipe(12,-71,-640,1,0));
    assert(!OSECloseSwipe(0,-150,-100,1,0));
    assert(!OSECloseSwipe(0,-150,-900,1,1));
    assert(!OSECloseSwipe(0,NAN,-900,1,0));
}
