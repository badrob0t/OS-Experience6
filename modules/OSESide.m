#define MODULE @"OSESide"
#define OTHER @"MountainCenter"
#import "Common.h"
typedef struct {int type; unsigned path; CGPoint point,previous; float distance; int orientation,oldOrientation;} Touch;
@interface NSObject (OSEPanel)
+ (id)sharedInstance;
- (BOOL)allowsShowNotificationsGesture;
- (BOOL)allowsHideNotificationsGesture;
- (BOOL)listViewIsActive;
- (BOOL)isAnimating;
- (void)showListViewAnimated:(BOOL)animated;
- (void)hideListViewAnimated:(BOOL)animated;
- (UIView *)slidingView;
- (UIView *)listView;
- (UIView *)tableView;
- (CGFloat)onscreenY;
- (CGFloat)offscreenY;
@end
static Class list,windowController;
static BOOL left;
static int fingers,margin;
static OSEEdge edge;
static void (*motion)(id,SEL,Touch *,unsigned,CGPoint);
static void (*slide)(UIView *,SEL,CGFloat);
#include "Controls.inc"
#include "Drawer.inc"
static void openFromEdge(void){
    if(!sideActive && !preparing && !closing && unlocked() && ![[list sharedInstance] listViewIsActive])
        showPanel();
}
// Attach to the existing OS desktop only. No transparent window over other apps.
@interface OSEDesktopEdge : NSObject<UIGestureRecognizerDelegate>
@end
@implementation OSEDesktopEdge
-(BOOL)gestureRecognizer:(UIGestureRecognizer*)g shouldReceiveTouch:(UITouch*)touch{
    CGPoint p=[touch locationInView:g.view];
    CGFloat w=g.view.bounds.size.width;
    return unlocked() && (left ? p.x<=margin : p.x>=w-margin);
}
-(BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other{
    return YES;
}
-(void)swiped:(UISwipeGestureRecognizer *)g{
    if(g.state==UIGestureRecognizerStateRecognized){
        NSLog(@"OSESide desktop swipe");
        openFromEdge();
    }
}
-(void)attach{
    for(UIWindow *window in [UIApplication sharedApplication].windows){
        UIViewController *root=window.rootViewController;
        if(![root isKindOfClass:NSClassFromString(@"OSViewController")] || !root.isViewLoaded)continue;
        for(UIGestureRecognizer *g in root.view.gestureRecognizers)if(g.delegate==self)return;
        UISwipeGestureRecognizer *swipe=[[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swiped:)];
        swipe.direction=left?UISwipeGestureRecognizerDirectionRight:UISwipeGestureRecognizerDirectionLeft;
        swipe.numberOfTouchesRequired=fingers;
        swipe.cancelsTouchesInView=NO;
        swipe.delaysTouchesBegan=NO;
        swipe.delaysTouchesEnded=NO;
        swipe.delegate=self;
        [root.view addGestureRecognizer:swipe];
        [swipe release];
        NSLog(@"OSESide desktop ready");
        return;
    }
}
@end

static void preview(void){ showPanel(); }
static void handle(id obj, SEL cmd,Touch *t,unsigned n,CGPoint centroid){
    // SpringBoard delivers system gestures on its input thread. Keep the
    // touch buffer there and pass only the by-value centroid to UIKit.
    static int tracking;
    int matches=t && n==fingers;
    int wasTracking=__atomic_exchange_n(&tracking,matches,__ATOMIC_RELAXED);
    BOOL start=matches && !wasTracking;
    if(matches)for(unsigned i=0;i<n;i++)start |= t[i].type==0;
    motion(obj,cmd,t,n,centroid);
    if(!matches && !wasTracking)return;
    double now=CFAbsoluteTimeGetCurrent();
    BOOL main=[NSThread isMainThread];
    dispatch_async(dispatch_get_main_queue(),^{
        static double last;
        static CGFloat width;
        static BOOL noted;
        if(!matches || sideActive || preparing || closing){
            edge=(OSEEdge){0};last=0;return;
        }
        if(!noted){NSLog(@"OSESide system gesture source %@",main?@"main":@"worker");noted=YES;}
        BOOL began=start || now-last>0.32;
        last=now;
        if(began){
            CGSize s=[UIScreen mainScreen].bounds.size;
            UIInterfaceOrientation o=[UIApplication sharedApplication].statusBarOrientation;
            width=UIInterfaceOrientationIsLandscape(o)?MAX(s.width,s.height):MIN(s.width,s.height);
            if(!unlocked()){edge=(OSEEdge){0};return;}
        }
        if(edgeStep(&edge,n,fingers,began,centroid.x,centroid.y,width,left,margin)){
            NSLog(@"OSESide system edge trigger");
            openFromEdge();
        }
    });
}
static void place(UIView *view,SEL cmd,CGFloat y){
    slide(view,cmd,y);
    if(!sideActive || preparing || closing || layingOut)return;
    CGFloat on=[view onscreenY], off=[view offscreenY];
    fraction=sideProgress(y,on,off);
    arrange(view);
    if(fraction==0)reportPosition(view);
}
static void (*reload)(UIView *,SEL);
static void reflow(UIView *view,SEL cmd){
    reload(view,cmd);
    if(sideActive && !preparing)arrange(view);
}
static void (*orient)(UIView *,SEL,int);
static void rotatePanel(UIView *view,SEL cmd,int o){
    orient(view,cmd,o);
    if(sideActive && !preparing)arrange(view);
}
static void (*resize)(UIView *,SEL,CGFloat,CGFloat,CGFloat);
static void sizeChanged(UIView *view,SEL cmd,CGFloat delta,CGFloat duration,CGFloat delay){
    resize(view,cmd,delta,duration,delay);
    if(sideActive && !preparing)arrange(view);
}
// Keep the original entry point on the lock screen. Edge requests call
// the list controller directly, so they never pass through this method.
static void (*stockTop)(id,SEL,id);
static void topGesture(id obj,SEL cmd,id gesture){
    if(!unlocked()){stockTop(obj,cmd,gesture);return;}
    static BOOL noted;
    if(!noted){NSLog(@"OSESide ignored top gesture");noted=YES;}
}
static void (*stockUp)(id,SEL,id);
static void upwardGesture(id obj,SEL cmd,id gesture){
    if(!sideActive || !unlocked()){stockUp(obj,cmd,gesture);return;}
    static BOOL noted;
    if(!noted){NSLog(@"OSESide ignored vertical dismissal");noted=YES;}
}
static BOOL installHooks(NSDictionary *p){
    Class ui=NSClassFromString(@"SBUIController");
    SEL top=@selector(handleShowNotificationsSystemGesture:);
    SEL up=@selector(handleHideNotificationsSystemGesture:);
    if(!signature(ui,up,"v12@0:4@8") || !signature(ui,top,"v12@0:4@8"))return NO;
    list=NSClassFromString(@"SBBulletinListController");
    windowController=NSClassFromString(@"SBBulletinWindowController");
    Class view=NSClassFromString(@"SBBulletinListView"), extractor=NSClassFromString(@"SBHandMotionExtractor");
    SEL gesture=@selector(extractHandMotionForActiveTouches:count:centroid:);
    SEL h=@selector(_iPadSlidingViewHeightInOrientation:);
    SEL end=@selector(_cleanupAfterHideListViewKeepingWindow:);
    SEL tear=@selector(_tearDownListViewKeepingWindow:);
    SEL dismissSelector=@selector(hideListViewAnimated:useFade:keepWindow:);
    SEL pan=@selector(handlePan:), begin=@selector(gestureRecognizerShouldBegin:);
    if(!signature(list,pan,"v12@0:4@8") || !signature(list,begin,"c12@0:4@8"))return NO;
    if(!signature(view,@selector(onscreenY),"f8@0:4") ||
       !signature(view,@selector(offscreenY),"f8@0:4") ||
       !signature(view,h,"f12@0:4i8") ||
       !signature(view,@selector(tableView),"@8@0:4") ||
       !signature(list,@selector(listView),"@8@0:4") ||
       !signature(list,end,"v12@0:4c8") ||
       !signature(list,tear,"v12@0:4c8") ||
       !signature(list,dismissSelector,"v20@0:4c8c12c16") ||
       ![list respondsToSelector:@selector(sharedInstance)] || ![windowController respondsToSelector:@selector(sharedInstance)] ||
       !signature(list,@selector(showListViewAnimated:),"v12@0:4c8") ||
       !signature(list,@selector(hideListViewAnimated:),"v12@0:4c8") ||
       !signature(list,@selector(listViewIsActive),"c8@0:4") ||
       !signature(list,@selector(isAnimating),"c8@0:4") ||
       !signature(windowController,@selector(allowsShowNotificationsGesture),"c8@0:4") ||
       !signature(windowController,@selector(allowsHideNotificationsGesture),"c8@0:4") ||
       !signature(view,@selector(slidingView),"@8@0:4") ||
       !signature(view,@selector(positionSlidingViewAtY:),"v12@0:4f8") ||
       !signature(extractor,gesture,"v24@0:4^{?=iI{CGPoint=ff}{CGPoint=ff}fii}8I12{CGPoint=ff}16"))return NO;
    hideControls=[[p objectForKey:@"HideControls"] boolValue];
    left=[[p objectForKey:@"Left"] boolValue];
    fingers=[[p objectForKey:@"Single"] boolValue]?1:2;
    margin=[[p objectForKey:@"Wide"] boolValue]?55:32;
    MSHookMessageEx(list,pan,(IMP)listPan,(IMP *)&systemPan);
    MSHookMessageEx(list,begin,(IMP)listBegin,(IMP *)&nativeBegin);
    MSHookMessageEx(list,end,(IMP)cleanup,(IMP *)&clean);
    MSHookMessageEx(list,tear,(IMP)removePanel,(IMP *)&teardown);
    MSHookMessageEx(list,dismissSelector,(IMP)dismiss,(IMP *)&hide);
    MSHookMessageEx(view,h,(IMP)drawerHeight,(IMP *)&height);
    MSHookMessageEx(view,@selector(positionSlidingViewAtY:),(IMP)place,(IMP *)&slide);
    MSHookMessageEx(extractor,gesture,(IMP)handle,(IMP *)&motion);
    if(signature(view,@selector(adjustLayoutForTableViewReload),"v8@0:4"))
        MSHookMessageEx(view,@selector(adjustLayoutForTableViewReload),(IMP)reflow,(IMP *)&reload);
    if(signature(view,@selector(layoutForOrientation:),"v12@0:4i8"))
        MSHookMessageEx(view,@selector(layoutForOrientation:),(IMP)rotatePanel,(IMP *)&orient);
    SEL sizeSelector=@selector(adjustLayoutForAnimatedTableViewContentHeightChange:duration:delay:);
    if(signature(view,sizeSelector,"v20@0:4f8f12f16")){
        MSHookMessageEx(view,sizeSelector,(IMP)sizeChanged,(IMP *)&resize);
    }
    if(motion && slide){
        MSHookMessageEx(ui,top,(IMP)topGesture,(IMP *)&stockTop);
        MSHookMessageEx(ui,up,(IMP)upwardGesture,(IMP *)&stockUp);
    }
    static OSEDesktopEdge *desktop;
    desktop=[OSEDesktopEdge new];
    for(int i=1;i<=3;i++)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)i*i*NSEC_PER_SEC),dispatch_get_main_queue(),^{[desktop attach];});
    enablePreview();
    return motion && slide;
}
