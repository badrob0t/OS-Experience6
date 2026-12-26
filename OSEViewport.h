#pragma once
#include <stdint.h>
#include <math.h>

static inline uint64_t OSEViewportSize(int mode, int orientation, float w, float h) {
    if ((mode!=1 && mode!=2) || orientation<1 || orientation>4 ||
        !(w>=320 && h>=240 && w<=1024 && h<=1024)) return 0;
    if (mode==2 && (w<480 || h<360)) return 0;
    return ((uint64_t)orientation<<32) | ((uint64_t)roundf(w)<<16) | (uint64_t)roundf(h);
}
#ifdef __OBJC__
#import <notify.h>
static inline NSString *OSEReadyChannel(NSString *identifier) {
    return [@"io.github.badrob0t.ose.ready." stringByAppendingString:identifier];
}
static inline NSString *OSEWindowChannel(NSString *identifier) {
    return [@"io.github.badrob0t.ose.windowed." stringByAppendingString:identifier];
}
static inline NSString *OSEChannel(NSString *identifier,BOOL ack) {
    return [NSString stringWithFormat:@"io.github.badrob0t.ose.%@.%@",ack?@"applied":@"size",identifier];
}
static inline void OSESendSize(int token,NSString *name,uint64_t state) {
    if (token>=0 && notify_set_state(token,state)==NOTIFY_STATUS_OK) notify_post(name.UTF8String);
}
#ifdef __cplusplus
extern "C"
#endif
void OSEStartViewport(void);
#endif
