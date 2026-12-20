#import <Foundation/Foundation.h>
#define OSEPath @"/var/mobile/Library/Preferences/com.eswick.osexperience.plist"
static inline float OSEValue(NSString *key,float fallback,float lo,float hi) {
    id n = [[NSDictionary dictionaryWithContentsOfFile:OSEPath] objectForKey:key];
    if (![n isKindOfClass:[NSNumber class]]) return fallback;
    float v = [n floatValue];
    return v>=lo && v<=hi ? v : fallback;
}
static inline float OSESpeed(void) {return OSEValue(@"SCROLL_TO_PANE_DURATION",1,.1,1.5);}
