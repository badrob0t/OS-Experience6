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
- (CGFloat)onscreenY;
- (CGFloat)offscreenY;
@end
static Class list,windowController;
static BOOL left;
static int fingers,margin;
static OSEEdge edge;
static void (*motion)(id,SEL,Touch *,unsigned,CGPoint);
static void (*slide)(UIView *,SEL,CGFloat);
static void showPanel(void){
    if(!unlocked())return;
    id controller=[list sharedInstance], gate=[windowController sharedInstance];
    if(!controller || [controller isAnimating])return;
    if([controller listViewIsActive]){
        if([gate allowsHideNotificationsGesture])[controller hideListViewAnimated:YES];
    }else if([gate allowsShowNotificationsGesture]){
        NSLog(@"OSESide show");
        [controller showListViewAnimated:YES];
    }
}
static void preview(void){ showPanel(); }
static void handle(id obj, SEL cmd,Touch *t,unsigned n,CGPoint centroid){
    BOOL fire=NO;
    if([NSThread isMainThread]){
        if(!t || n!=fingers)edge=(OSEEdge){0};
        else {
            CGSize size=[UIScreen mainScreen].bounds.size;
            UIInterfaceOrientation o=t[0].orientation;
            CGFloat w=UIInterfaceOrientationIsLandscape(o)?MAX(size.width,size.height):MIN(size.width,size.height);
            static double last;
            double now=CFAbsoluteTimeGetCurrent();
            BOOL began=now-last>0.32;
            if(began)NSLog(@"OSESide gesture fingers %u orientation %d",n,o);
            last=now;
            CGFloat x=0,y=0;
            for(unsigned i=0;i<n;i++){
                began|=t[i].type==0 && t[i].distance<2;
                x+=t[i].point.x/n;y+=t[i].point.y/n;
            }
            if(began && (x<85 || x>w-85))NSLog(@"OSESide edge start width %.0f orientation %d",w,o);
            fire=edgeStep(&edge,n,fingers,began,x,y,w,left,margin);
        }
    }
    motion(obj,cmd,t,n,centroid);
    if(fire)dispatch_async(dispatch_get_main_queue(),^{NSLog(@"OSESide edge trigger");showPanel();});
}
static void adjust(UIView *view,CGFloat y,BOOL moving){
    if(!unlocked())return;
    UIView *panel=[view slidingView];
    UIView *parent=panel.superview;
    if(!parent || panel==view || !CGAffineTransformIsIdentity(panel.transform))return;
    CGRect f=panel.frame;
    CGFloat w=parent.bounds.size.width;
    static int count;
    if(count++<4)NSLog(@"OSESide panel %@ parent %@ view %@ y %.1f on %.1f off %.1f",NSStringFromCGRect(f),NSStringFromCGRect(parent.bounds),NSStringFromCGRect(view.frame),y,[view onscreenY],[view offscreenY]);
    if(f.size.width<200 || f.size.width>w-10)return;
    CGFloat x=CGRectGetMinX(parent.bounds)+sideX(w,f.size.width,left);
    if(moving){
        CGFloat on=[view onscreenY],off=[view offscreenY];
        if(on-off>40 && isfinite(y)){
            CGFloat progress=MIN(1,MAX(0,(y-off)/(on-off)));
            x+=(left?-1:1)*(1-progress)*(f.size.width+16);
            f.origin.y=0;
        }
    }
    if(!moving)f.origin.y=0;
    f.origin.x=x;
    if(!CGRectEqualToRect(f,panel.frame))panel.frame=f;
    if(count<5)NSLog(@"OSESide final %@",NSStringFromCGRect(panel.frame));
}
static void place(UIView *view,SEL cmd,CGFloat y){
    slide(view,cmd,y);
    adjust(view,y,YES);
}
static void (*reload)(UIView *,SEL);
static void reflow(UIView *view,SEL cmd){
    reload(view,cmd);
    if([[list sharedInstance] listViewIsActive])adjust(view,0,NO);
}
static void (*orient)(UIView *,SEL,int);
static void rotatePanel(UIView *view,SEL cmd,int o){
    orient(view,cmd,o);
    if([[list sharedInstance] listViewIsActive])adjust(view,0,NO);
}
static void (*resize)(UIView *,SEL,CGFloat,CGFloat,CGFloat);
static void sizeChanged(UIView *view,SEL cmd,CGFloat delta,CGFloat duration,CGFloat delay){
    resize(view,cmd,delta,duration,delay);
    if([[list sharedInstance] listViewIsActive])adjust(view,0,NO);
}
static BOOL installHooks(NSDictionary *p){
    list=NSClassFromString(@"SBBulletinListController");
    windowController=NSClassFromString(@"SBBulletinWindowController");
    Class view=NSClassFromString(@"SBBulletinListView"), extractor=NSClassFromString(@"SBHandMotionExtractor");
    SEL gesture=@selector(extractHandMotionForActiveTouches:count:centroid:);
    if(!signature(view,@selector(onscreenY),"f8@0:4") ||
       !signature(view,@selector(offscreenY),"f8@0:4") ||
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
    left=[[p objectForKey:@"Left"] boolValue];
    fingers=[[p objectForKey:@"Single"] boolValue]?1:2;
    margin=[[p objectForKey:@"Wide"] boolValue]?55:32;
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
    enablePreview();
    return motion && slide;
}
