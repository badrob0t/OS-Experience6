#include "../OverviewPolicy.h"
#include <assert.h>
int main(void) {
    assert(OSECloseThumbnail(2,-48,0));
    assert(OSECloseThumbnail(-3,-24,-500));
    assert(!OSECloseThumbnail(5,-9,-700));
    assert(!OSECloseThumbnail(88,-70,-900));
    assert(!OSECloseThumbnail(0,65,700));
    assert(!OSECloseThumbnail(0,-52,130));
    assert(OSECloseThumbnail(12,-71,-640));
    assert(!OSECloseThumbnail(0,NAN,-900));
}
