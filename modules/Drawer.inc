static const NSTimeInterval drawerDuration=0.30;
static const UIViewAnimationOptions drawerOptions=UIViewAnimationOptionCurveEaseOut|UIViewAnimationOptionBeginFromCurrentState;
// Keep the notification list and its system lifecycle. Only an edge request
// uses this geometry. Lock-screen presentations pass through.
static BOOL sideActive,preparing,layingOut,closing;
static CGFloat fraction;
static UIView *desktopView;
static CGFloat originalX;
static NSUInteger generation;
static void shiftDesktop(CGFloat dx){
    if(!desktopView && dx!=0){
        for(UIWindow *w in [UIApplication sharedApplication].windows){
            UIViewController *root=w.rootViewController;
            if(![root isKindOfClass:NSClassFromString(@"OSViewController")] || !root.isViewLoaded)continue;
            desktopView=[root.view retain];
            originalX=desktopView.bounds.origin.x;
            break;
        }
    }
    if(!desktopView)return;
    CGRect bounds=desktopView.bounds;
    bounds.origin.x=originalX-dx;
    if(!CGRectEqualToRect(bounds,desktopView.bounds))desktopView.bounds=bounds;
    if(dx==0){[desktopView release];desktopView=nil;}
}
static CGRect initialTable;
static UIView *adjustedTable;
static void resetDrawer(void){
    sideActive=NO;
    detachControls();
    if (adjustedTable.superview) adjustedTable.frame=initialTable;
    [adjustedTable release];adjustedTable=nil;
    sideActive=preparing=closing=NO;
    fraction=0;
    generation++;
    shiftDesktop(0);
}
@interface OSESideClose : NSObject<UIGestureRecognizerDelegate>
@end
@implementation OSESideClose
-(BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b{
    return YES;
}
-(BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch{
    if(!sideActive || preparing || closing || !unlocked())return NO;
    UIView *panel=[[[list sharedInstance] listView] slidingView];
    if(inControls(g.view,[touch locationInView:g.view]))return NO;
    return panel && panel.window==g.view && CGRectContainsPoint(panel.bounds,[touch locationInView:panel]);
}
-(BOOL)gestureRecognizerShouldBegin:(UIPanGestureRecognizer *)g{
    UIView *view=[[list sharedInstance] listView];
    if(!sideActive || !view || closing || preparing || !unlocked())return NO;
    CGPoint v=[g velocityInView:view];
    if(v.x==0 && v.y==0)v=[g translationInView:view];
    return (left?-v.x:v.x)>1.25f*fabsf(v.y);
}
-(void)close:(UIPanGestureRecognizer *)g{
    if(!sideActive || preparing || closing || !unlocked())return;
    if(g.state!=UIGestureRecognizerStateChanged && g.state!=UIGestureRecognizerStateEnded)return;
    id controller=[list sharedInstance];
    UIView *view=[controller listView];
    if(!view || view.window!=g.view)return;
    CGPoint d=[g translationInView:view];
    if(!closeSwipe(d.x,d.y,left) || [controller isAnimating])return;
    NSLog(@"OSESide outward pan");
    [controller hideListViewAnimated:YES];
}
@end
static void closeGesture(UIView *panel){
    static OSESideClose *target;
    static char key;
    UIWindow *window=panel.window;
    if(!window || objc_getAssociatedObject(window,&key))return;
    if(!target)target=[OSESideClose new];
    UIPanGestureRecognizer *g=[[UIPanGestureRecognizer alloc] initWithTarget:target action:@selector(close:)];
    g.minimumNumberOfTouches=1;
    g.maximumNumberOfTouches=2;
    g.delegate=target;
    g.cancelsTouchesInView=NO;
    g.delaysTouchesBegan=NO;
    g.delaysTouchesEnded=NO;
    [window addGestureRecognizer:g];
    [g release];
    objc_setAssociatedObject(window,&key,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// The list controller owns a second recognizer in addition to the system
// edge gesture. Do not feed its vertical drag path while the drawer is open.
static void (*systemPan)(id,SEL,UIPanGestureRecognizer *);
static void listPan(id obj,SEL cmd,UIPanGestureRecognizer *pan){
    if(!sideActive || !unlocked()){systemPan(obj,cmd,pan);return;}
    if(closing || preparing)return;
    if(pan.state!=UIGestureRecognizerStateChanged && pan.state!=UIGestureRecognizerStateEnded)return;
    CGPoint d=[pan translationInView:[obj listView]];
    CGPoint p=[pan locationInView:[obj listView]];
    if(inControls([obj listView],CGPointMake(p.x-d.x,p.y-d.y)))return;
    if(!closeSwipe(d.x,d.y,left))return;
    NSLog(@"OSESide list outward pan");
    [obj hideListViewAnimated:YES];
}
static BOOL (*nativeBegin)(id,SEL,UIGestureRecognizer *);
static BOOL listBegin(id obj,SEL cmd,UIGestureRecognizer *g){
    if(!sideActive || !unlocked() || ![g isKindOfClass:[UIPanGestureRecognizer class]])
        return nativeBegin(obj,cmd,g);
    UIView *view=[obj listView];
    if(!view || preparing || closing)return NO;
    CGPoint p=[g locationInView:view], move=[(UIPanGestureRecognizer *)g translationInView:view];
    if(inControls(view,CGPointMake(p.x-move.x,p.y-move.y)))return NO;
    CGPoint d=[(UIPanGestureRecognizer *)g velocityInView:view];
    if(d.x==0 && d.y==0)d=[(UIPanGestureRecognizer *)g translationInView:view];
    if((left?-d.x:d.x)<=1.25f*fabsf(d.y)){
        static BOOL noted;
        if(!noted){NSLog(@"OSESide list ignored vertical pan");noted=YES;}
        return NO;
    }
    return nativeBegin(obj,cmd,g);
}
static BOOL arrange(UIView *view){
    if(!sideActive || layingOut || !view)return NO;
    UIView *panel=[view slidingView],*parent=panel.superview;
    if(!parent || panel==view)return NO;
    // iOS records currentY separately, then translates the list. Consume only
    // the translation. Never discard a rotation or scale from another owner.
    CGAffineTransform t=panel.transform;
    if(t.a!=1 || t.d!=1 || t.b!=0 || t.c!=0)return NO;
    if(t.tx!=0 || t.ty!=0)panel.transform=CGAffineTransformIdentity;
    CGSize size=parent.bounds.size;
    CGFloat width=panel.bounds.size.width;
    if(width<200 || width>=size.width || size.height<450){
        NSLog(@"OSESide unexpected bounds %@ panel %@",NSStringFromCGSize(size),NSStringFromCGRect(panel.frame));
        return NO;
    }
    layingOut=YES;
    @try {
        OSEGeometry r=sideLayout(size.width,size.height,width,left,fraction);
        CGRect f=CGRectMake(r.x,r.y,r.width,r.height);
        if(!CGRectEqualToRect(f,panel.frame))panel.frame=f;
        UIView *table=[view tableView];
        if(table && [table isDescendantOfView:panel] && table.superview){
            CGRect tf=table.frame;
            CGFloat bottom=[panel convertPoint:CGPointMake(0,r.height) toView:table.superview].y;
            if(bottom>tf.origin.y && bottom<=r.height+50){
                if (!hideControls && width>=360 && sideActive && !closing && unlocked()) {
                    CGRect strip=CGRectMake(0,20,width,132);
                    CGFloat start=[panel convertPoint:CGPointMake(0,CGRectGetMaxY(strip)) toView:table.superview].y;
                    if (bottom-start>240 && start>=tf.origin.y-1) {
                        if (!controls && !adjustedTable) {
                            adjustedTable=[table retain]; initialTable=tf;
                            @try {
                                controls=[[OSESwitcherControls alloc] initWithFrame:strip];
                                if (controls) {
                                    [panel addSubview:controls];
                                    NSLog(@"OSESide controls ready, table %@ start %.0f",NSStringFromCGRect(tf),start);
                                }
                            } @catch(NSException *exception) {
                                detachControls();
                                NSLog(@"OSESide controls skipped %@",exception.name);
                            }
                        }
                        if (controls) {
                            if (!CGRectEqualToRect(controls.frame,strip)) controls.frame=strip;
                            tf.origin.y=start;
                        }
                    }
                }
                tf.size.height=bottom-tf.origin.y;
                if(!CGRectEqualToRect(tf,table.frame))table.frame=tf;
            }
        }
        arrangeControlLinen(view,panel);
        shiftDesktop(r.desktop);
    } @finally { layingOut=NO; }
    return YES;
}
static void reportPosition(UIView *view){
    UIView *panel=[view slidingView];
    NSLog(@"OSESide panel %@ in %@ desktop %.0f",NSStringFromCGRect(panel.frame),
          NSStringFromCGSize(panel.superview.bounds.size),desktopView.bounds.origin.x);
}
static void showPanel(void){
    if(!unlocked())return;
    static CFAbsoluteTime lastRequest;
    CFAbsoluteTime now=CFAbsoluteTimeGetCurrent();
    if(now-lastRequest<0.65)return;
    id controller=[list sharedInstance], gate=[windowController sharedInstance];
    if(!controller || [controller isAnimating] || preparing)return;
    if([controller listViewIsActive]){
        if([gate allowsHideNotificationsGesture]){
            lastRequest=now;
            [controller hideListViewAnimated:YES];
        }
        return;
    }
    if(![gate allowsShowNotificationsGesture])return;
    lastRequest=now;
    unsigned token=++generation;
    sideActive=preparing=YES;
    fraction=0;
    BOOL animated=[UIView areAnimationsEnabled];
    BOOL ready=NO;
    @try {
        [UIView setAnimationsEnabled:NO];
        [controller showListViewAnimated:NO];
        UIView *created=[controller listView];
        NSLog(@"OSESide created %@ bounds %@ window %d active %d", NSStringFromClass([created class]),NSStringFromCGRect(created.bounds),!!created.window,[controller listViewIsActive]);
        if(sideActive && created)ready=arrange(created);
    } @finally {
        preparing=NO;
        [UIView setAnimationsEnabled:animated];
    }
    if(!ready){
        NSLog(@"OSESide native fallback");

        resetDrawer();
        return;
    }
    UIView *view=[controller listView];
    closeGesture([view slidingView]);
    reportPosition(view);
    [UIView animateWithDuration:drawerDuration delay:0 options:drawerOptions animations:^{
        fraction=1;
        arrange(view);
    } completion:^(BOOL finished){
        if(token==generation && sideActive){arrange(view);reportPosition(view);}
    }];
}
static CGFloat (*height)(UIView *,SEL,int);
static CGFloat drawerHeight(UIView *view,SEL cmd,int orientation){
    if(!sideActive || !unlocked())return height(view,cmd,orientation);
    CGSize b=[UIScreen mainScreen].bounds.size;
    return UIInterfaceOrientationIsLandscape(orientation)?MIN(b.height,b.width):MAX(b.height,b.width);
}
static void (*clean)(id,SEL,BOOL);
static void cleanup(id obj,SEL cmd,BOOL keep){
    if(sideActive)resetDrawer();
    clean(obj,cmd,keep);
}
static void (*teardown)(id,SEL,BOOL);
static void removePanel(id obj,SEL cmd,BOOL keep){
    if(sideActive)resetDrawer();
    teardown(obj,cmd,keep);
}
static void (*hide)(id,SEL,BOOL,BOOL,BOOL);
static void dismiss(id obj,SEL cmd,BOOL animated,BOOL fade,BOOL keep){
    if(!sideActive || preparing || !animated || !unlocked()){
        if(sideActive)resetDrawer();
        hide(obj,cmd,animated,fade,keep);
        return;
    }
    if(closing)return;
    closing=YES;
    unsigned token=++generation;
    [UIView animateWithDuration:drawerDuration delay:0 options:drawerOptions animations:^{
        fraction=0;
        arrange([obj listView]);
    } completion:^(BOOL finished){
        if(token!=generation || !sideActive)return;
        reportPosition([obj listView]);
        resetDrawer();
        hide(obj,cmd,NO,fade,keep);
    }];
}
