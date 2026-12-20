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
static void handle(id obj, SEL cmd,Touch *t,unsigned n,CGPoint centroid){
    BOOL fire=NO;
    if([NSThread isMainThread]){
        if(!t || n!=fingers || t[0].type>2 || t[0].type<0)edge=(OSEEdge){0};
        else {
            CGSize size=[UIScreen mainScreen].bounds.size;
            UIInterfaceOrientation o=t[0].orientation;
            CGFloat w=UIInterfaceOrientationIsLandscape(o)?MAX(size.width,size.height):MIN(size.width,size.height);
            BOOL began=NO;
            CGFloat x=0,y=0;
            for(unsigned i=0;i<n;i++){
                began|=t[i].type==0;
                x+=t[i].point.x/n;y+=t[i].point.y/n;
            }
            fire=edgeStep(&edge,n,fingers,began,x,y,w,left,margin);
        }
    }
    motion(obj,cmd,t,n,centroid);
    if(fire)dispatch_async(dispatch_get_main_queue(),^{showPanel();});
}
static void place(UIView *view, SEL cmd,CGFloat y){
    slide(view,cmd,y);
    if(!unlocked())return;
    UIView *panel=[view slidingView];
    if(!panel || panel.superview!=view || !CGAffineTransformIsIdentity(panel.transform))return;
    CGRect f=panel.frame;
    CGFloat w=view.bounds.size.width;
    if(f.size.width<240 || f.size.width>w-24)return;
    CGFloat x=CGRectGetMinX(view.bounds)+sideX(w,f.size.width,left);
    if(fabsf(f.origin.x-x)>0.5){f.origin.x=x;panel.frame=f;}
}
static BOOL installHooks(NSDictionary *p){
    list=NSClassFromString(@"SBBulletinListController");
    windowController=NSClassFromString(@"SBBulletinWindowController");
    Class view=NSClassFromString(@"SBBulletinListView"), extractor=NSClassFromString(@"SBHandMotionExtractor");
    SEL gesture=@selector(extractHandMotionForActiveTouches:count:centroid:);
    if(![list respondsToSelector:@selector(sharedInstance)] || ![windowController respondsToSelector:@selector(sharedInstance)] ||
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
    return motion && slide;
}
