#define MODULE @"OSECards"
#define OTHER @"Emblem"
#import "Common.h"
@interface UIView (OSEBanner)
- (UIView *)banner;
@end
@interface NSObject (OSETestBanner)
+ (id)sharedInstance;
- (void)showTestBanner;
@end
static void preview(void){
    Class cls=NSClassFromString(@"SBBulletinBannerController");
    if([cls respondsToSelector:@selector(sharedInstance)] && signature(cls,@selector(showTestBanner),"v8@0:4"))
        [[cls sharedInstance] showTestBanner];
}
static Class bulletin;
static void (*original)(UIView *,SEL,CGRect);
static BOOL left,reported;
static void (*layout)(UIView *,SEL);
static void align(UIView *host,SEL cmd){
    layout(host,cmd);
    if(!unlocked() || ![[host banner] isKindOfClass:bulletin])return;
    UIView *parent=host.superview;
    CGFloat width=parent.bounds.size.width;
    if(width<600 || width>2048 || !CGAffineTransformIsIdentity(host.transform))return;
    CGRect f=host.frame;
    if(f.size.width<240 || f.size.width>width-24)return;
    CGFloat x=CGRectGetMinX(parent.bounds)+sideX(width,f.size.width,left)+(left?12:-12);
    if(fabsf(f.origin.x-x)>0.5)host.center=CGPointMake(host.center.x+x-f.origin.x,host.center.y);
}
static void position(UIView *host,SEL cmd,CGRect frame){
    static int count;
    if(count++<4)NSLog(@"OSECards frame %@ parent %@ banner %@ unlocked %d",NSStringFromCGRect(frame),NSStringFromCGRect(host.superview.bounds),NSStringFromClass([[host banner] class]),unlocked());
    if(unlocked() && [[host banner] isKindOfClass:bulletin]){
        UIView *parent=host.superview;
        CGFloat width=parent.bounds.size.width;
        if(width<600){
            CGSize screen=[UIScreen mainScreen].bounds.size;
            CGFloat portrait=MIN(screen.width,screen.height),landscape=MAX(screen.width,screen.height);
            CGFloat centered=2*CGRectGetMidX(frame);
            width=fabsf(centered-landscape)<fabsf(centered-portrait)?landscape:portrait;
        }
        if(width>=600 && width<=2048 && frame.size.width>=300 && frame.size.height>0 && frame.size.height<180){
            frame.size.width=MIN(frame.size.width,360);
            frame.origin.x=CGRectGetMinX(parent.bounds)+sideX(width,frame.size.width,left)+(left?12:-12);
            if(!reported){NSLog(@"OSECards positioned");reported=YES;}
        }
    }
    original(host,cmd,frame);
}
static BOOL installHooks(NSDictionary *prefs){
    Class cls=NSClassFromString(@"SBBannerAndShadowView");
    bulletin=NSClassFromString(@"SBBulletinBannerView");
    left=[[prefs objectForKey:@"Left"] boolValue];
    if(!bulletin || !signature(cls,@selector(banner),"@8@0:4") ||
       !signature(cls,@selector(setBannerFrame:),"v24@0:4{CGRect={CGPoint=ff}{CGSize=ff}}8"))return NO;
    MSHookMessageEx(cls,@selector(setBannerFrame:),(IMP)position,(IMP *)&original);
    if(signature(cls,@selector(_layoutSubviews),"v8@0:4"))
        MSHookMessageEx(cls,@selector(_layoutSubviews),(IMP)align,(IMP *)&layout);
    enablePreview();
    return original!=NULL;
}
