#import <UIKit/UIKit.h>
#import "OSESettings.h"
#import "OSEViewport.h"

// The host surface remains screen-sized. Preserve the root view's top-left
// corner in its own coordinate system, including status bar insets.
static int requestToken=-1, replyToken=-1;
static int windowToken=-1;
static int readyToken=-1;
static int cachedMode=-1;
static BOOL hideBar;
static UIView *resized;
static CGRect original;
static CGPoint originalCenter;
static CGAffineTransform originalTransform;
static UIInterfaceOrientation savedOrientation;
static void restoreRoot(void) {
    if (!resized) return;
    UIView *root=resized;
    resized=nil;
    @try {
        root.transform=originalTransform;
        root.bounds=original;
        root.center=originalCenter;
        [root setNeedsLayout];
        [root layoutIfNeeded];
    } @finally { [root release]; }
}
static BOOL applySize(UIView *root,CGSize screen,CGSize target,UIInterfaceOrientation orientation) {
    if (!root || !root.window || !root.superview || CGRectIsEmpty(root.bounds)) return NO;
    if (root!=resized || savedOrientation!=orientation) {
        restoreRoot();
        original=root.bounds;
        originalCenter=root.center;
        originalTransform=root.transform;
        if (fabs(original.size.width-screen.width)>2 || fabs(original.size.height-screen.height)>48) return NO;
        resized=[root retain];
        savedOrientation=orientation;
    }
    CGRect b=original;
    // Keep the app surface at 1:1. UIKit converts touches through this
    // fixed transform, while the content gets twice as many logical points.
    CGSize visible=target;
    if (!hideBar) visible.height-=MAX(0,screen.height-original.size.height);
    b.size=CGSizeMake(2*visible.width,2*visible.height);
    CGSize delta=CGSizeApplyAffineTransform(CGSizeMake((visible.width-original.size.width)*0.5,
        (visible.height-original.size.height)*0.5),originalTransform);
    CGAffineTransform half=CGAffineTransformScale(originalTransform,0.5,0.5);
    if (!CGAffineTransformEqualToTransform(root.transform,half)) root.transform=half;
    root.bounds=b;
    root.center=CGPointMake(originalCenter.x+delta.width,originalCenter.y+delta.height);
    [root setNeedsLayout];
    [root layoutIfNeeded];
    return CGSizeEqualToSize(root.bounds.size,b.size) && CGAffineTransformEqualToTransform(root.transform,half);
}
static UIView *contentRoot(UIWindow *window,CGSize screen) {
    if (!window || window.windowLevel!=UIWindowLevelNormal || window.hidden) return nil;
    if (resized && resized.window==window) return resized;
    UIViewController *controller=window.rootViewController;
    if (controller.isViewLoaded && controller.view.window==window) return controller.view;
    // Older UIKit apps install their content directly under UIWindow.
    for (UIView *v in window.subviews) {
        if (!v.hidden && fabs(v.bounds.size.width-screen.width)<=2 &&
            fabs(v.bounds.size.height-screen.height)<=48) return v;
    }
    return nil;
}
static void syncViewport(void) {
    uint64_t value=0;
    if (requestToken<0 || notify_get_state(requestToken,&value)!=NOTIFY_STATUS_OK) return;
    if (!value && !resized) return;
    NSString *key=[NSBundle mainBundle].bundleIdentifier;
    UIApplication *app=[UIApplication sharedApplication];
    UIInterfaceOrientation o=app.statusBarOrientation;
    CGSize screen=[UIScreen mainScreen].bounds.size;
    if (UIInterfaceOrientationIsLandscape(o)) screen=CGSizeMake(screen.height,screen.width);
    CGSize target=CGSizeMake((value>>16)&65535,value&65535);
    BOOL ok=NO;
    BOOL animations=[UIView areAnimationsEnabled];
    [UIView setAnimationsEnabled:NO];
    unsigned reason=0;
    @try {
        if (cachedMode<0) { cachedMode=OSEAppMode(key); hideBar=OSEHideBar(key); }
        int mode=cachedMode;
        UIView *root=contentRoot(app.keyWindow,screen);
        if (!root) for (UIWindow *candidate in app.windows) {
            root=contentRoot(candidate,screen);
            if (root) break;
        }
        if (!mode) reason=1;
        else if ((value>>32)!=o) reason=2;
        else if (value!=OSEViewportSize(mode,o,target.width,target.height) ||
                 target.width>screen.width || target.height>screen.height) reason=3;
        else if (!root) reason=4;
        else {
            ok=applySize(root,screen,target,o);
            if (!ok) reason=5;
        }
        if (!ok) restoreRoot();
    } @catch (NSException *exception) {
        @try { restoreRoot(); } @catch (NSException *ignored) {}
        ok=NO; reason=6;
    } @finally { [UIView setAnimationsEnabled:animations]; }
    OSESendSize(replyToken,OSEChannel(key,YES),value?(value|((uint64_t)reason<<48)):0);
}
// Report the app's own bar without changing its fullscreen preferences.
static void syncWindow(BOOL activated) {
    uint64_t active=0;
    UIApplication *app=[UIApplication sharedApplication];
    if (!app || windowToken<0 || notify_get_state(windowToken,&active)!=NOTIFY_STATUS_OK || !active) return;
    CGSize bar=app.statusBarFrame.size;
    unsigned inset=app.statusBarHidden?0:MIN(40,roundf(MIN(bar.width,bar.height)));
    OSESendSize(readyToken,OSEReadyChannel([NSBundle mainBundle].bundleIdentifier),inset|(activated?256:0));
    syncViewport();
}
void OSEStartViewport(void) {
    NSString *key=[NSBundle mainBundle].bundleIdentifier;
    if (!key.length || requestToken>=0 || ![[NSBundle mainBundle].bundlePath hasSuffix:@".app"]) return;
    if (notify_register_check(OSEChannel(key,YES).UTF8String,&replyToken)!=NOTIFY_STATUS_OK) return;
    if (notify_register_dispatch(OSEChannel(key,NO).UTF8String,&requestToken,dispatch_get_main_queue(),^(int token){
        syncViewport();
    })!=NOTIFY_STATUS_OK) { notify_cancel(replyToken);replyToken=-1;return; }
    if (notify_register_check(OSEReadyChannel(key).UTF8String,&readyToken)!=NOTIFY_STATUS_OK) readyToken=-1;
    if (notify_register_dispatch(OSEWindowChannel(key).UTF8String,&windowToken,dispatch_get_main_queue(),^(int token){
        syncWindow(NO);
    })!=NOTIFY_STATUS_OK) windowToken=-1;
    int modeToken;
    notify_register_dispatch(OSEModeChanged,&modeToken,dispatch_get_main_queue(),^(int token){
        cachedMode=-1;
        syncViewport();
    });
    NSNotificationCenter *nc=[NSNotificationCenter defaultCenter];
    for (NSString *name in @[UIApplicationDidFinishLaunchingNotification,UIApplicationDidBecomeActiveNotification,UIApplicationDidChangeStatusBarFrameNotification,UIApplicationDidChangeStatusBarOrientationNotification,UIApplicationWillChangeStatusBarOrientationNotification]) {
        [nc addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *n){
            if ([n.name isEqual:UIApplicationWillChangeStatusBarOrientationNotification]) restoreRoot();
            else dispatch_async(dispatch_get_main_queue(),^{
                cachedMode=-1;
                syncWindow([n.name isEqual:UIApplicationDidBecomeActiveNotification]);
            });
        }];
    }
}
