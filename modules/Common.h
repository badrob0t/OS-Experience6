#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <unistd.h>
#import "Policy.h"
extern void MSHookMessageEx(Class,SEL,IMP,IMP *);
#define SETTINGS @"/var/mobile/Library/Preferences/io.github.badrob0t." MODULE @".plist"
#define MARKER SETTINGS @".starting"
#define ORIGINAL @"/Library/MobileSubstrate/DynamicLibraries/" OTHER @".dylib"
static BOOL signature(Class cls,SEL sel,const char *type){
    Method m=class_getInstanceMethod(cls,sel);
    return m && !strcmp(method_getTypeEncoding(m),type);
}
@interface UIApplication (OSELockCheck)
- (BOOL)isLocked;
@end
static BOOL unlocked(void){
    return [NSThread isMainThread] && [[UIApplication sharedApplication] respondsToSelector:@selector(isLocked)] &&
        ![(id)[UIApplication sharedApplication] isLocked];
}
static BOOL installHooks(NSDictionary *prefs);
__attribute__((constructor)) static void startModule(void){
    @autoreleasepool {
        if(![[NSBundle mainBundle].bundleIdentifier isEqual:@"com.apple.springboard"]) return;
        NSDictionary *prefs=[NSDictionary dictionaryWithContentsOfFile:SETTINGS];
        if(![[prefs objectForKey:@"Enabled"] isEqual:@YES]) return;
        if(!access(ORIGINAL.fileSystemRepresentation,F_OK)){
            NSLog(@"%@ skipped: original installed",MODULE); return;
        }
        if(!access(MARKER.fileSystemRepresentation,F_OK)){
            NSLog(@"%@ skipped: previous startup incomplete",MODULE); return;
        }
        if(![[NSData data] writeToFile:MARKER atomically:YES])return;
        if(!installHooks(prefs)){
            NSLog(@"%@ skipped: incompatible runtime",MODULE);
            unlink(MARKER.fileSystemRepresentation);return;
        }
        NSLog(@"%@ active",MODULE);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,45LL*NSEC_PER_SEC),dispatch_get_main_queue(),^{
            unlink(MARKER.fileSystemRepresentation);
        });
    }
}
// One-shot preview from the module's own settings. Do not open a panel while locked.
static void preview(void);
static void previewRequest(CFNotificationCenterRef center,void *observer,CFStringRef name,const void *object,CFDictionaryRef info){
    dispatch_async(dispatch_get_main_queue(),^{
        if(unlink([SETTINGS @".preview" fileSystemRepresentation])==0 && unlocked())preview();
    });
}
static void enablePreview(void){
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),NULL,previewRequest,
        (CFStringRef)MODULE,NULL,CFNotificationSuspensionBehaviorDeliverImmediately);
}
