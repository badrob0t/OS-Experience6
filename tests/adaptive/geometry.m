#import "../../OSEViewport.m"
#import <assert.h>
static int called;
static void testAck(CFNotificationCenterRef c,void *observer,CFStringRef name,const void *object,CFDictionaryRef info) { called++; }
int main(void) { @autoreleasepool {
    assert(!OSEViewportSize(0,1,384,512));
    assert(!OSEViewportSize(2,1,384,512));
    assert(OSEViewportSize(2,1,480,360));
    assert(!OSEViewportSize(1,1,NAN,240));
    NSString *channel=OSEChannel(@"test-window",YES);
    int token=-1;
    notify_register_check(channel.UTF8String,&token);
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),&called,testAck,(CFStringRef)channel,NULL,CFNotificationSuspensionBehaviorDeliverImmediately);
    OSESendSize(token,channel,OSEViewportSize(1,1,384,512));
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
    if (!called) { puts("no acknowledgement");return 2; }
    for (int hide=0;hide<=1;hide++) for (int inset=0;inset<=20;inset+=20) for (int i=1;i<=4;i++) {
        hideBar=hide;
        CGSize size=i>2?CGSizeMake(1024,768):CGSizeMake(768,1024);
        UIWindow *window=[[UIWindow alloc] initWithFrame:CGRectMake(0,0,768,1024)];
        UIView *root=[[UIView alloc] initWithFrame:CGRectMake(0,inset,size.width,size.height-inset)];
        root.transform=CGAffineTransformMakeRotation(i==1?0:i==2?M_PI:i==3?M_PI_2:-M_PI_2);
        [window addSubview:root];
        UIView *bar=[[UIView alloc] initWithFrame:CGRectMake(0,0,size.width,44)];
        bar.autoresizingMask=UIViewAutoresizingFlexibleWidth;
        [root addSubview:bar];
        CGPoint start=[root convertPoint:CGPointZero toView:window];
        if (!applySize(root,size,CGSizeMake(384,512),i) || bar.bounds.size.width!=768 || bar.bounds.size.height!=44) return 3;
        CGPoint after=[root convertPoint:CGPointZero toView:window];
        if (fabs(start.x-after.x)>0.1 || fabs(start.y-after.y)>0.1) return 4;
        CGRect toolbar=[bar convertRect:bar.bounds toView:window];
        if (fabs(MIN(toolbar.size.width,toolbar.size.height)-22)>0.1) return 6;
        if (!applySize(root,size,CGSizeMake(490,420),i) || bar.bounds.size.width!=980) return 7;
        toolbar=[bar convertRect:bar.bounds toView:window];
        if (fabs(MIN(toolbar.size.width,toolbar.size.height)-22)>0.1) return 8;
        CGPoint hit=[root convertPoint:[root convertPoint:CGPointMake(20,42) toView:window] fromView:window];
        if (fabs(hit.x-20)>0.1 || fabs(hit.y-42)>0.1) return 9;
        for (int step=0;step<=60;step++) {
            CGSize target=CGSizeMake(512-step*2,708-step*4);
            if (!applySize(root,size,target,i)) return 10;
            CGPoint pt=[root convertPoint:CGPointZero toView:window];
            if (fabs(pt.x-start.x)>.1 || fabs(pt.y-start.y)>.1) return 11;
            if (bar.bounds.size.width!=2*target.width || root.bounds.size.height!=2*(target.height-(hide?0:inset))) return 12;
        }
        restoreRoot();
        if (bar.bounds.size.width!=size.width || root.bounds.size.height!=size.height-inset) return 5;
        [bar release];[root release];[window release];
    }
    puts("PASS: 512x708 snap, 976 live sizes, both bar settings, with/without status inset, four orientations, fixed 50% toolbar, touch conversion, restored layout, notification");
}}
