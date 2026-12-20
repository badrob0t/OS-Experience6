#define MODULE @"OSECards"
#define OTHER @"Emblem"
#import "Common.h"
@interface UIView (OSEBanner)
- (UIView *)banner;
@end
static Class bulletin;
static void (*original)(UIView *,SEL,CGRect);
static BOOL left,reported;
static void position(UIView *host,SEL cmd,CGRect frame){
    if(unlocked() && [[host banner] isKindOfClass:bulletin]){
        UIView *parent=host.superview;
        CGFloat width=parent.bounds.size.width;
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
    return original!=NULL;
}
