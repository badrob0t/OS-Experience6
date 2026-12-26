#import <Foundation/Foundation.h>
#define OSEPath @"/var/mobile/Library/Preferences/com.eswick.osexperience.plist"
static inline float OSEValue(NSString *key,float fallback,float lo,float hi) {
    id n = [[NSDictionary dictionaryWithContentsOfFile:OSEPath] objectForKey:key];
    if (![n isKindOfClass:[NSNumber class]]) return fallback;
    float v = [n floatValue];
    return v>=lo && v<=hi ? v : fallback;
}
static inline float OSESpeed(void) {return OSEValue(@"SCROLL_TO_PANE_DURATION",1,.1,1.5);}

#define OSEModeChanged "io.github.badrob0t.ose.windowMode"
static inline NSString *OSEModeKey(NSString *identifier) {
    return [@"WindowMode." stringByAppendingString:identifier ?: @""];
}
static inline int OSEAppMode(NSString *identifier) {
    return (int)OSEValue(OSEModeKey(identifier),0,0,2);
}

// 0 portrait, 1 landscape, 2 keep the app's orientation.
static inline NSString *OSEOrientationKey(NSString *identifier) {
    return [@"WindowOrientation." stringByAppendingString:identifier ?: @""];
}
static inline int OSEAppOrientation(NSString *identifier) {
    return (int)OSEValue(OSEOrientationKey(identifier),0,0,2);
}

static inline NSString *OSEHideBarKey(NSString *identifier) {
    return [@"WindowHideStatusBar." stringByAppendingString:identifier ?: @""];
}
static inline BOOL OSEHideBar(NSString *identifier) {
    return OSEValue(OSEHideBarKey(identifier),[identifier isEqual:@"com.apple.Preferences"],0,1)!=0;
}

// A missing or zero override follows the global launch setting.
static inline NSString *OSELaunchKey(NSString *identifier) {
    return [@"LaunchMode." stringByAppendingString:identifier ?: @""];
}
static inline BOOL OSELaunchWindowed(NSDictionary *settings, NSString *identifier) {
    id choice=[settings objectForKey:OSELaunchKey(identifier)];
    if ([choice isEqual:@1]) return YES;
    if ([choice isEqual:@2]) return NO;
    return ![[settings objectForKey:@"WINDOWED_LAUNCH"] isEqual:@0];
}
