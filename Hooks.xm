#import "OSEViewport.h"
#import "OSESettings.h"
#import "include.h"
#import "OSViewController.h"
#import "OSAppPane.h"
#import <dispatch/dispatch.h>
#import <GraphicsServices/GraphicsServices.h>
#import <UIKit/UIKit.h>
#import "launchpad/UIImage+StackBlur.h"
#import <mach/mach_time.h>
#import <IOKit/hid/IOHIDEventSystem.h>
#import <substrate.h>
#import "OSRemoteRenderLayer.h"


extern "C" void BKSTerminateApplicationForReasonAndReportWithDescription(NSString *app, int a, int b, NSString *description);
extern "C" CFTypeRef SecTaskCopyValueForEntitlement(/*SecTaskRef*/void* task, CFStringRef entitlement, CFErrorRef *error);//In Security.framework

#define notificationCenterID @"com.eswick.osexperience.notificationCenter"

%group SpringBoard //Springboard hooks


%hook SBWallpaperView

- (BOOL)_shouldShowGradientOverWallpaper{
	return false;
}

%end

%hook SBAppContextHostView

+ (Class)layerClass{
	return [OSRemoteRenderLayer class];
}

- (void)setManager:(id)manager{
	[(OSRemoteRenderLayer*)self.layer setManager:manager];
	%orig;
}

%end

static UIImageView *dockDragImage;
static unsigned dockRotation;
static BOOL rotatingDock, dockWasHidden, dockMasked;

static void finishDockRotation(unsigned token) {
    if (!rotatingDock || token!=dockRotation) return;
    OSViewController *vc=[OSViewController sharedInstance];
    BOOL animations=[UIView areAnimationsEnabled];
    [UIView setAnimationsEnabled:NO];
    @try {
        [vc oseEndDockRotation];
        [vc.dock layoutIfNeeded];
    } @finally {
        if (dockMasked) vc.dock.hidden=dockWasHidden;
        dockDragImage.hidden=NO;
        rotatingDock=NO;
        [UIView setAnimationsEnabled:animations];
    }
}

static unsigned maskRotatingDock(NSTimeInterval duration) {
    OSViewController *vc=[OSViewController sharedInstance];
    if (!vc.dock) return 0;
    if (!rotatingDock) dockWasHidden=vc.dock.hidden;
    rotatingDock=YES;
    dockMasked=![vc oseBeginDockRotation];
    if (dockMasked) {
        vc.dock.hidden=YES;
        dockDragImage.hidden=YES;
        [vc.slider updateDockPosition];
    }
    unsigned token=++dockRotation;
    // Also recover from interrupted rotations with no animation completion.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)((duration+0.15)*NSEC_PER_SEC)),
        dispatch_get_main_queue(),^{finishDockRotation(token);});
    return token;
}

%hook SBUIController



- (BOOL)activateSwitcher{

	if([[OSViewController sharedInstance] missionControlIsActive])
		[[OSViewController sharedInstance] setMissionControlActive:false animated:true];
	else
		[[OSViewController sharedInstance] setMissionControlActive:true animated:true];
	return true;
}


-(id)init{
	self = %orig;

	[[self rootView] removeFromSuperview];

	OSViewController *viewController = [OSViewController sharedInstance];


	[[UIApp keyWindow] setRootViewController:viewController];
	[viewController.view setFrame:[[UIScreen mainScreen] bounds]];


	CPDistributedMessagingCenter *messagingCenter;
	messagingCenter = [CPDistributedMessagingCenter centerNamed:@"com.eswick.osexperience.backboardserver"];

	NSArray *keys = [NSArray arrayWithObjects:@"context", nil];
	NSArray *objects = [NSArray arrayWithObjects:[NSNumber numberWithInt:[[UIApp keyWindow] _contextId]], nil];
	NSDictionary *dictionary = [NSDictionary dictionaryWithObjects:objects forKeys:keys];

	[messagingCenter sendMessageAndReceiveReplyName:@"setKeyWindowContext" userInfo:dictionary];
	return self;
}



- (void)window:(id)window willRotateToInterfaceOrientation:(int)orientation duration:(double)duration {
    maskRotatingDock(duration);
    %orig;
}

- (void)window:(id)arg1 willAnimateRotationToInterfaceOrientation:(int)arg2 duration:(double)arg3{
    unsigned token=maskRotatingDock(arg3);
	%orig;


	int degrees = 0;

	switch(arg2){
		case UIInterfaceOrientationPortrait:
			degrees = 0;
			break;
		case UIInterfaceOrientationPortraitUpsideDown:
			degrees = 180;
			break;
		case UIInterfaceOrientationLandscapeLeft:
			degrees = 270;
			break;
		case UIInterfaceOrientationLandscapeRight:
			degrees = 90;
			break;
	}

	
	
	[[OSSlider sharedInstance] setPageIndexPlaceholder:[[OSSlider sharedInstance] currentPageIndex]];


	[UIView animateWithDuration:arg3 delay:0.0 options: UIViewAnimationCurveEaseOut animations:^{
		UIView *osView = [[OSViewController sharedInstance] view];
		osView.transform = CGAffineTransformMakeRotation(DegreesToRadians(degrees));
		[osView setFrame:[[UIScreen mainScreen] bounds]];
		[[objc_getClass("SBIconController") sharedInstance] willAnimateRotationToInterfaceOrientation:arg2 duration:arg3];
	}completion:^(BOOL finished){
        if (finished && token) dispatch_async(dispatch_get_main_queue(),^{finishDockRotation(token);});
    }];

	[[OSSlider sharedInstance] willRotateToInterfaceOrientation:arg2 duration:arg3];
	[[OSThumbnailView sharedInstance] willRotateToInterfaceOrientation:arg2 duration:arg3];


	[[objc_getClass("SBIconController") sharedInstance] prepareToRotateFolderAndSlidingViewsToOrientation:arg2];


	[[[[OSViewController sharedInstance] iconContentView] wallpaperView] setOrientation:arg2 duration:arg3];
}


%end




%hook SBScaleGestureRecognizer


-(BOOL)sendsTouchesCancelledToApplication{
	return true;
}

-(BOOL)shouldReceiveTouches{
	return false;
}

%end


%hook SBPanGestureRecognizer

-(BOOL)sendsTouchesCancelledToApplication{
	return true;
}

-(BOOL)shouldReceiveTouches{
	if([self isKindOfClass:[%c(SBOffscreenSwipeGestureRecognizer) class]])
		return true;
	else
		return false;


}

%end



%hook SpringBoard

-(void)sendEvent:(id)arg1{
	if([arg1 isKindOfClass:[%c(UIMotionEvent) class]]){
		%orig;
		return;
	}

	GSEventRef event = [arg1 _gsEvent];
    if (!event) { %orig; return; }
    const int eventType = GSEventGetType(event);

	if(eventType == kGSEventDeviceOrientationChanged){
		for(OSAppPane *appPane in [[OSPaneModel sharedInstance] panes]){
			if(![appPane isKindOfClass:[OSAppPane class]])
				continue;

			[[appPane application] rotateToInterfaceOrientation:GSEventDeviceOrientation(event)];
		}
	}

	if(eventType == kGSEventKeyUp || eventType == kGSEventKeyDown){
		if([[[OSSlider sharedInstance] currentPane] isKindOfClass:[OSAppPane class]] && ![[OSViewController sharedInstance] launchpadIsActive]){
			const GSEventRecord* record = _GSEventGetGSEventRecord(event);
			GSSendEvent(record, (mach_port_t)[[(OSAppPane*)[[OSSlider sharedInstance] currentPane] application] eventPort]);
			return;
		}else if([[[OSSlider sharedInstance] currentPane] isKindOfClass:[OSDesktopPane class]] && ![[OSViewController sharedInstance] launchpadIsActive]){
			OSDesktopPane *pane = (OSDesktopPane*)[[OSSlider sharedInstance] currentPane];
			if([pane activeWindow]){
				if([[pane activeWindow] isKindOfClass:[OSAppWindow class]]){
					const GSEventRecord* record = _GSEventGetGSEventRecord(event);
					GSSendEvent(record, (mach_port_t)[[(OSAppWindow*)[pane activeWindow] application] eventPort]);
				}
			}
		}
	}

	%orig;
}

- (void)_handleMenuButtonEvent{
	if([[%c(SBAwayController) sharedAwayController] isLocked])
		return;
	if([[OSViewController sharedInstance] launchpadIsActive])
		[[OSViewController sharedInstance] setLaunchpadActive:false animated:true];
	else
		[[OSViewController sharedInstance] setLaunchpadActive:true animated:true];
}

- (void)applicationDidFinishLaunching:(id)arg1{
	%orig;

	CPDistributedNotificationCenter* notificationCenter = [CPDistributedNotificationCenter centerNamed:notificationCenterID];
	[notificationCenter startDeliveringNotificationsToMainThread];
 
	NSNotificationCenter* nc = [NSNotificationCenter defaultCenter];
	[nc addObserver:self
       	selector:@selector(notificationRecieved:)
        name:@"cancelTouches"
        object:notificationCenter
    ];
}

%new
- (void)notificationRecieved:(NSNotification *)notification {
	[UIApp _cancelAllTouches];
}

%end



%hook SBHandMotionExtractor

- (void)extractHandMotionForActiveTouches:(SBGestureRecognizerTouchData *)arg1 count:(unsigned int)arg2 centroid:(struct CGPoint)arg3{

    if (arg1 && arg2 > 0 && arg2 < 4 && arg1[0].type == 0) {
        OSViewController *controller = [OSViewController sharedInstance];
        OSDesktopPane *pane = (OSDesktopPane *)controller.slider.currentPane;
        if (!controller.launchpadActive && !controller.missionControlActive &&
            [pane isKindOfClass:[OSDesktopPane class]] && pane.windows.count) {
            CGPoint point = [controller.view convertPoint:arg1[0].location toView:pane];
            for (OSAppWindow *window in [pane.subviews reverseObjectEnumerator]) {
                if (![window isKindOfClass:[OSAppWindow class]] || window.hidden) continue;
                if (![window pointInside:[pane convertPoint:point toView:window] withEvent:nil]) continue;
                if (pane.subviews.lastObject != window) [pane bringSubviewToFront:window];
                pane.activeWindow = window;
                break;
            }
        }
    }

	%orig;
}
%end



%hook SBApplication

- (void)setDisplaySetting:(unsigned int)arg1 value:(id)arg2{
	%orig;
	if(arg1 == 5){//Rotation changed
		for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
			if([pane isKindOfClass:[OSDesktopPane class]]){
				for(OSAppWindow *window in pane.subviews){
					if(![window isKindOfClass:[OSAppWindow class]])
						continue;
					if(window.application == self){
						[window applicationDidRotate];
						return;
					}
				}
				continue;
			}else if(![pane isKindOfClass:[OSAppPane class]])
				continue;

			if([(OSAppPane*)pane application] == self){

			}
		}
	}
}

-(void)didExitWithInfo:(id)arg1 type:(int)arg2{

	OSAppPane *appPane = nil;

	for(OSAppPane *pane in [[OSPaneModel sharedInstance] panes]){
		if(![pane isKindOfClass:[OSAppPane class]])
			continue;

		if(pane.application == self)
			appPane = pane;
	}


	if(appPane){
		[[OSPaneModel sharedInstance] removePane:appPane];
	}else{

		for(OSDesktopPane *desktop in [[OSPaneModel sharedInstance] panes]){
			if(![desktop isKindOfClass:[OSDesktopPane class]])
				continue;

			for(OSAppWindow *window in desktop.windows){
				if(![window isKindOfClass:[OSAppWindow class]])
					continue;
				if(window.application == self){
					if (desktop.activeWindow == window) desktop.activeWindow = nil;
                    [desktop.windows removeObject:window];
					[window removeFromSuperview];
                    break;
				}
			}

		}
	}



    %orig;
}


-(void)didSuspend{
	
	OSAppPane *appPane = nil;

	for(OSAppPane *pane in [[OSPaneModel sharedInstance] panes]){
		if(![pane isKindOfClass:[OSAppPane class]])
			continue;

		if(pane.application == self)
			appPane = pane;
	}

	if(appPane){
		[[OSPaneModel sharedInstance] removePane:appPane];
	}


	CPDistributedMessagingCenter *messagingCenter;
	messagingCenter = [CPDistributedMessagingCenter centerNamed:@"com.eswick.osexperience.backboardserver"];

	NSArray *keys = [NSArray arrayWithObjects:@"bundleIdentifier", @"performOriginals", nil];
	NSArray *objects = [NSArray arrayWithObjects:[self displayIdentifier], [NSNumber numberWithBool:false], nil];
	NSDictionary *dictionary = [NSDictionary dictionaryWithObjects:objects forKeys:keys];

	[messagingCenter sendMessageName:@"setApplicationPerformOriginals" userInfo:dictionary];


	%orig;
}

%new
-(void)rotateToInterfaceOrientation:(int)orientation{

	uint8_t orientationEvent[sizeof(GSEventRecord) + sizeof(GSDeviceOrientationInfo)] = {0};

	struct GSOrientationEvent {
        GSEventRecord record;
        GSDeviceOrientationInfo orientationInfo;
    } * event = (struct GSOrientationEvent*) &orientationEvent;
    
	event->record.type = kGSEventDeviceOrientationChanged;
	event->record.timestamp = mach_absolute_time();
	event->record.senderPID = getpid();
	event->record.infoSize = sizeof(GSDeviceOrientationInfo);
	event->orientationInfo.orientation = orientation;
	
	
	GSSendEvent((GSEventRecord*)event, (mach_port_t)[self eventPort]);

}

-(void)willActivate{
	%orig;
	[self addToSlider];
 
}

- (void)didLaunch:(BKSApplicationProcessInfo*)arg1{
	%orig;
	if([arg1 suspended]){
		return;
	}

	[self addToSlider];

}


%new
-(void)addToSlider{
    OSPaneModel *model = [OSPaneModel sharedInstance];
    OSSlider *slider = [OSSlider sharedInstance];
    OSViewController *controller = [OSViewController sharedInstance];
    // Both willActivate and didLaunch can arrive for a single launch.
    for (OSPane *pane in model.panes) {
        if ([pane isKindOfClass:[OSAppPane class]] && [(OSAppPane *)pane application] == self)
            return;
    }
    OSDesktopPane *desktop = [model firstDesktopPane];
    for (OSDesktopPane *candidate in model.panes) {
        if (![candidate isKindOfClass:[OSDesktopPane class]]) continue;
        if (candidate == slider.currentPane) desktop = candidate;
        for (OSAppWindow *window in candidate.windows) {
            if (![window isKindOfClass:[OSAppWindow class]] || window.application != self) continue;
            if (controller.missionControlActive) [controller setMissionControlActive:NO animated:NO];
            if (window.superview == candidate) {
                [candidate bringSubviewToFront:window];
                candidate.activeWindow = window;
                [window setNeedsLayout];
            }
            if (slider.currentPane != candidate) [slider scrollToPane:candidate animated:YES];
            return;
        }
    }
    if (desktop && OSELaunchWindowed([NSDictionary dictionaryWithContentsOfFile:OSEPath], [self bundleIdentifier])) {
        if (controller.missionControlActive) [controller setMissionControlActive:NO animated:NO];
        OSAppWindow *window = [[OSAppWindow alloc] initWithApplication:self];
        if (window.appView) {
            window.delegate = desktop;
            CGFloat offset = (desktop.windows.count % 5) * 22;
            window.center = CGPointMake(CGRectGetMidX(desktop.bounds) + offset,
                                        CGRectGetMidY(desktop.bounds) + offset);
            [desktop addSubview:window];
            [window bringSubviewToFront:window.windowBar];
            desktop.activeWindow = window;
            [window setNeedsLayout];
            if (slider.currentPane != desktop) [slider scrollToPane:desktop animated:YES];
            [self activate];
            [window release];
            return;
        }
        [window release];
    }
    {
		OSAppPane *appPane = [[OSAppPane alloc] initWithDisplayIdentifier:[self bundleIdentifier]];

		int appViewDegrees = 0;

		switch([UIApp statusBarOrientation]){
			case UIInterfaceOrientationPortrait:
				appViewDegrees = 0;
				break;
			case UIInterfaceOrientationPortraitUpsideDown:
				appViewDegrees = 180;
				break;
			case UIInterfaceOrientationLandscapeLeft:
				appViewDegrees = 90;
				break;
			case UIInterfaceOrientationLandscapeRight:
				appViewDegrees = 270;
				break;
		}

		UIView *appView = [appPane appView];
		appView.transform = CGAffineTransformMakeRotation(DegreesToRadians(appViewDegrees));
		CGRect frame = [appView frame];
		frame.origin = CGPointMake(0, 0);
		[appView setFrame:frame];


		[[OSPaneModel sharedInstance] addPaneToBack:appPane];
		[self activate];
		[appPane release];
	}

}

- (void)activate{
	CPDistributedMessagingCenter *messagingCenter = [CPDistributedMessagingCenter centerNamed:@"com.eswick.osexperience.backboardserver"];

	NSArray *keys = [NSArray arrayWithObjects:@"bundleIdentifier", nil];
	NSArray *objects = [NSArray arrayWithObjects:[self displayIdentifier], nil];
	NSDictionary *dictionary = [NSDictionary dictionaryWithObjects:objects forKeys:keys];

	[messagingCenter sendMessageName:@"activate" userInfo:dictionary];
}



%new
- (void)suspend{

    
	CPDistributedMessagingCenter *messagingCenter = [CPDistributedMessagingCenter centerNamed:@"com.eswick.osexperience.backboardserver"];

	NSArray *keys = [NSArray arrayWithObjects:@"bundleIdentifier", @"performOriginals", nil];
	NSArray *objects = [NSArray arrayWithObjects:[self displayIdentifier], [NSNumber numberWithBool:true], nil];
	NSDictionary *dictionary = [NSDictionary dictionaryWithObjects:objects forKeys:keys];

	[messagingCenter sendMessageName:@"setApplicationPerformOriginals" userInfo:dictionary];


	BKSTerminateApplicationForReasonAndReportWithDescription([self bundleIdentifier], 3, 0, 0);

}


%end


%hook SBFolderSlidingView

- (id)initWithPosition:(int)arg1 folderView:(id)arg2{
	self = %orig;

	[[self valueForKey:@"dockView"] setHidden:true];
	[[self valueForKey:@"outgoingDockView"] setHidden:true];
	[[self valueForKey:@"wallpaperView"] setImage:[[[[OSViewController sharedInstance] iconContentView] wallpaperView] image]];


	return self;
}


%end

%hook SBAwayController

-(void)lock{
	[[OSViewController sharedInstance] setLaunchpadActive:false animated:false];
    %orig;
}

- (void)setLocked:(BOOL)arg1{
	if(!arg1){
		[UIView animateWithDuration:0.25 delay:0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{	
			[[(SpringBoard*)UIApp statusBarWindow] setAlpha:0.0];
		}completion:^(BOOL finished){
		}];
	}else{
		[[(SpringBoard*)UIApp statusBarWindow] setAlpha:1.0];
	}
	%orig;
}

%end



// SpringBoard moves the grabbed icon into its own content view, which
// is transparent outside Launchpad. Mirror just that icon during the drag.
static SBIconView *dockDragSource;

static SBIconView *dockIconForItem(UIView *container,id item) {
    for (UIView *view in container.subviews) {
        if ([view isKindOfClass:objc_getClass("SBIconView")]) {
            SBIconView *icon=(SBIconView *)view;
            if (icon==item || icon.icon==item) return icon;
        } else {
            SBIconView *found=dockIconForItem(view,item);
            if (found) return found;
        }
    }
    return nil;
}

static void finishDockDrag(void) {
    if (!dockDragImage) return;
    [dockDragImage removeFromSuperview];
    [dockDragImage release]; dockDragImage=nil;
    [dockDragSource release]; dockDragSource=nil;
    [[OSViewController sharedInstance] oseMovingDockIcon:NO];
}

static void beginDockDrag(SBIconView *icon) {
    if (rotatingDock || !icon || dockDragSource==icon) return;
    OSViewController *vc=[OSViewController sharedInstance];
    if (vc.launchpadActive || vc.launchpadAnimating || ![icon isDescendantOfView:vc.dock]) return;
    CGSize size=icon.bounds.size;
    if (size.width<=0 || size.height<=0 || size.width>256 || size.height>256) return;
    finishDockDrag();
    UIGraphicsBeginImageContextWithOptions(size,NO,0);
    CGContextRef context=UIGraphicsGetCurrentContext();
    if (context) [icon.layer renderInContext:context];
    UIImage *image=UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (!image) return;
    dockDragSource=[icon retain];
    dockDragImage=[[UIImageView alloc] initWithImage:image];
    dockDragImage.userInteractionEnabled=NO;
    dockDragImage.center=[icon.superview convertPoint:icon.center toView:vc.view];
    [vc.view addSubview:dockDragImage];
    [vc oseMovingDockIcon:YES];
}

%hook SBIconView
- (void)setIsGrabbed:(BOOL)grabbed {
    if (grabbed) beginDockDrag(self);
    %orig;
    if (!grabbed && dockDragSource==self) finishDockDrag();
}
%end

%hook SBIconController

- (void)moveIconToWindow:(id)item {
    OSViewController *vc=[OSViewController sharedInstance];
    if (!vc.launchpadActive && !dockDragImage) beginDockDrag(dockIconForItem(vc.dock,item));
    %orig;
}
- (void)noteGrabbedIconLocationChangedWithTouch:(UITouch *)touch {
    %orig;
    if (!dockDragImage) return;
    if ([[OSViewController sharedInstance] launchpadIsActive]) { finishDockDrag(); return; }
    if ([touch respondsToSelector:@selector(locationInView:)])
        dockDragImage.center=[touch locationInView:dockDragImage.superview];
    else if (dockDragSource.superview)
        dockDragImage.center=[dockDragSource.superview convertPoint:dockDragSource.center toView:dockDragImage.superview];
}
- (void)moveIconFromWindow:(id)item toIconList:(id)list {
    %orig;
    finishDockDrag();
}
- (void)setGrabbedIcon:(id)item {
    %orig;
    if (!item) finishDockDrag();
}
- (void)setIsEditing:(BOOL)editing {
    %orig;
    if (!editing) finishDockDrag();
}



-(void)iconWasTapped:(SBApplicationIcon*)arg1{
	if(![[arg1 application] isRunning]){
		[arg1 launchFromViewSwitcher];
	}else{
		[[arg1 application] addToSlider];
	}


	for(OSAppPane *pane in [[OSSlider sharedInstance] subviews]){
		if(![pane isKindOfClass:[OSAppPane class]])
			continue;

		if(pane.application == arg1.application){
			[[OSSlider sharedInstance] scrollToPane:pane animated:true];
		}
	}

}


-(void)iconTapped:(SBIconView*)arg1{
    if(![[OSViewController sharedInstance] launchpadIsActive]){
        %orig;
        return;
    }
    
    if([[arg1 icon] isFolderIcon] || [[arg1 icon] isNewsstandIcon]){
        [[arg1 icon] launch];
    }else{
        [[OSViewController sharedInstance] deactivateLaunchpadWithIconView:arg1];
        %orig;
    }

}


%end


//App launch animations
%hook SBAppToAppTransitionView


-(id)initWithFrame:(CGRect)arg1{
	self = %orig;
	[self setHidden:true];
	return self;
}


%end


%hook SBUIAnimationZoomUpApp

- (void)_startAnimation{
	[self animationDidStop:@"AnimateResumption" finished:[NSNumber numberWithInt:1] context:0x0];
	[self _cleanupAnimation];
}

%end

//Multitasking things
%hook BKSWorkspace

- (id)topApplication{
	return nil;
}

%end

MSHook (CFTypeRef, SecTaskCopyValueForEntitlement, void *task, CFStringRef entitlement, CFErrorRef *error){
	CFTypeRef value = _SecTaskCopyValueForEntitlement(task, entitlement, error);

	NSString *nsEntitlement = (NSString*)entitlement;
	if([nsEntitlement isEqualToString:@"com.apple.springboard.openurlinbackground"]){
		value = kCFBooleanTrue;
	}
	
	return value;
}

%end




//Backboard hooks


%group Backboard

static unsigned int springBoardContext;
static BOOL missionControlActive;

%hook BKWorkspaceServerManager

-(id)init{
	self = %orig;


	CPDistributedMessagingCenter *messagingCenter;
	messagingCenter = [CPDistributedMessagingCenter centerNamed:@"com.eswick.osexperience.backboardserver"];
	[messagingCenter runServerOnCurrentThread];
	[messagingCenter registerForMessageName:@"activate" target:self selector:@selector(handleMessageNamed:withUserInfo:)];
	[messagingCenter registerForMessageName:@"setApplicationPerformOriginals" target:self selector:@selector(handleMessageNamed:withUserInfo:)];
	[messagingCenter registerForMessageName:@"setKeyWindowContext" target:self selector:@selector(handleMessageNamed:withUserInfo:)];
	[messagingCenter registerForMessageName:@"setMissionControlActivated" target:self selector:@selector(handleMessageNamed:withUserInfo:)];
	[messagingCenter registerForMessageName:@"setMissionControlDeactivated" target:self selector:@selector(handleMessageNamed:withUserInfo:)];
	return self;
}


%new
- (NSDictionary *)handleMessageNamed:(NSString *)name withUserInfo:(NSDictionary *)userinfo {
	if([name isEqualToString:@"activate"]){
	
		BKApplication *application = [self applicationForBundleIdentifier:[userinfo objectForKey:@"bundleIdentifier"]];

		BKWorkspaceServer *server = [self workspaceForApplication:application];
	
		[server _activate:application activationSettings:nil deactivationSettings:nil token:[objc_getClass("BKSWorkspaceActivationToken") token]];
	
	}else if([name isEqualToString:@"setApplicationPerformOriginals"]){
		BKApplication *application = [self applicationForBundleIdentifier:[userinfo objectForKey:@"bundleIdentifier"]];
		[application setPerformOriginals:[[userinfo objectForKey:@"performOriginals"] boolValue]];
		
	}else if([name isEqualToString:@"setKeyWindowContext"]){
		springBoardContext = [(NSNumber*)[userinfo objectForKey:@"context"] intValue];
	}else if([name isEqualToString:@"setMissionControlActivated"]){
		missionControlActive = true;
	}else if([name isEqualToString:@"setMissionControlDeactivated"]){
		missionControlActive = false;
	}

	return nil;
}

- (unsigned int)currentEventPort{
	return [self portForBundleIdentifier:@"com.apple.springboard"];
}
%end





static CPDistributedNotificationCenter *center;

%hook BKWorkspaceServer

- (id)init{
	self = %orig;

	NSNotificationCenter* nc = [NSNotificationCenter defaultCenter];
  	[nc addObserver:self
        selector:@selector(clientDidStartListening:)
        name:@"CPDistributedNotificationCenterClientDidStartListeningNotification"
        object:center
    ];

	return self;
}

%new
- (void)cancelAllTouches{
	[center postNotificationName:@"cancelTouches" userInfo:nil];
}

%end






%hook BKApplication

static char originalsKey;

%new
- (void)setPerformOriginals:(BOOL)performOriginals{
	objc_setAssociatedObject(self, &originalsKey, [NSNumber numberWithBool:performOriginals], OBJC_ASSOCIATION_RETAIN);
}

%new
- (BOOL)performOriginals{
	return [objc_getAssociatedObject(self, &originalsKey) boolValue];
}


-(void)_deactivate:(id)arg1{
	if([self performOriginals]){
		%orig;
	}
}

%end

%hook BKSWorkspace

- (id)topApplication{
	return nil;
}

%end

//Gesture fix
static BOOL OSGestureInProgress = false;
%hook CAWindowServerDisplay

- (unsigned int)contextIdAtPosition:(CGPoint)arg1{
	if(springBoardContext && (OSGestureInProgress || missionControlActive)){
		return springBoardContext;
	}else{
		return %orig;
	}
}
%end

static IOHIDEventSystemCallback eventCallback = NULL;

BOOL resetTouches(void* target, void* refcon, IOHIDServiceRef service, IOHIDEventRef event){
	IOHIDEventRef eventNegator = IOHIDEventCreateCopy(kCFAllocatorDefault, event);

	if (!eventNegator) return NO;
    CFArrayRef children = IOHIDEventGetChildren(eventNegator);
    if (!children) { CFRelease(eventNegator); return NO; }

	for(int i = 0; i < CFArrayGetCount(children); i++){
		IOHIDEventSetIntegerValue((IOHIDEventRef)CFArrayGetValueAtIndex(children, i), kIOHIDEventFieldDigitizerTouch, 0);
		IOHIDEventSetIntegerValue((IOHIDEventRef)CFArrayGetValueAtIndex(children, i), kIOHIDEventFieldDigitizerRange, 0);
		IOHIDEventSetIntegerValue((IOHIDEventRef)CFArrayGetValueAtIndex(children, i), kIOHIDEventFieldDigitizerEventMask, 3);
	}

	eventCallback(target, refcon, service, eventNegator);

	for(int i = 0; i < CFArrayGetCount(children); i++){
		IOHIDEventSetIntegerValue((IOHIDEventRef)CFArrayGetValueAtIndex(children, i), kIOHIDEventFieldDigitizerTouch, 1);
		IOHIDEventSetIntegerValue((IOHIDEventRef)CFArrayGetValueAtIndex(children, i), kIOHIDEventFieldDigitizerRange, 1);
		IOHIDEventSetIntegerValue((IOHIDEventRef)CFArrayGetValueAtIndex(children, i), kIOHIDEventFieldDigitizerEventMask, 3);
	}

	eventCallback(target, refcon, service, eventNegator);

	CFRelease(eventNegator);
    return YES;
}

void handle_event (void* target, void* refcon, IOHIDServiceRef service, IOHIDEventRef event) {
	if(IOHIDEventGetType(event) == kIOHIDEventTypeDigitizer){
		CFArrayRef children = IOHIDEventGetChildren(event);
        if (!children) {
            eventCallback(target, refcon, service, event);
            return;
        }
		
		int count = 0;

		for(int i = 0; i < CFArrayGetCount(children); i++){
			int value = IOHIDEventGetIntegerValue((IOHIDEventRef)CFArrayGetValueAtIndex(children, i), kIOHIDEventFieldDigitizerTouch);
			if(value == 1 && ++count == 4) break;
		}

		if(count >= 4){
			if(!OSGestureInProgress){
				OSGestureInProgress = true;
				[[[%c(BKWorkspaceServerManager) sharedInstance] currentWorkspace] cancelAllTouches];
				if (resetTouches(target, refcon, service, event)) return;
                OSGestureInProgress = NO;
			}
		}else if(count == 0){
			OSGestureInProgress = false;
		}
	}
	eventCallback(target, refcon, service, event);
}

MSHook(Boolean, IOHIDEventSystemOpen, IOHIDEventSystemRef system, IOHIDEventSystemCallback callback, void* target, void* refcon, void* unused){
	if (!callback || (eventCallback && eventCallback != callback))
        return _IOHIDEventSystemOpen(system, callback, target, refcon, unused);
    eventCallback = callback;
	return _IOHIDEventSystemOpen(system, handle_event, target, refcon, unused);
}

%end
//End (gesture fix)

%group other

static BOOL networkActivity;

%hook UIApplication

- (id)init{
	self = %orig;
    if (self) OSEStartViewport();

	CPDistributedNotificationCenter* notificationCenter = [CPDistributedNotificationCenter centerNamed:notificationCenterID];
	[notificationCenter startDeliveringNotificationsToMainThread];
 
	NSNotificationCenter* nc = [NSNotificationCenter defaultCenter];
	[nc addObserver:self
       	selector:@selector(notificationRecieved:)
        name:@"cancelTouches"
        object:notificationCenter
    ];

	return self;
}

%new
- (void)notificationRecieved:(NSNotification *)notification {
		[UIApp _cancelAllTouches];
}

- (BOOL)isNetworkActivityIndicatorVisible{
	return networkActivity;
}

- (void)setNetworkActivityIndicatorVisible:(BOOL)arg1{
	networkActivity = arg1;

	UIStatusBarData *current = [UIStatusBarServer getStatusBarData];
    if (!current) { %orig; return; }
    UIStatusBarData data = *current;
	data.itemIsEnabled[22] = arg1;
	[[UIApp statusBar] forceUpdateToData:&data animated:true];
}

%end

%hook UIStatusBar
- (void)statusBarServer:(id)arg1 didReceiveStatusBarData:(UIStatusBarData *)arg2 withActions:(int)arg3{
	if (arg2) arg2->itemIsEnabled[22] = networkActivity;
	%orig;
}
%end

%end


__attribute__((constructor))
static void initialize() {
    @autoreleasepool {
        // Leave Cydia's status bar and input handling to UIKit.
        if ([[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.saurik.Cydia"] ||
            !OSEValue(@"ENABLED",1,0,1)) return;
    }
	if([[[NSBundle mainBundle] bundleIdentifier] isEqualToString:@"com.apple.backboardd"]){
		%init(Backboard);
		MSHookFunction(&IOHIDEventSystemOpen, MSHake(IOHIDEventSystemOpen));

		center = [CPDistributedNotificationCenter centerNamed:notificationCenterID];
  		[center runServer];
  		[center retain];
	}else if([[[NSBundle mainBundle] bundleIdentifier] isEqualToString:@"com.apple.springboard"]){
		%init(SpringBoard);
		MSHookFunction(&SecTaskCopyValueForEntitlement, &$SecTaskCopyValueForEntitlement, &_SecTaskCopyValueForEntitlement);
	}else{
		%init(other);
	}
	
}
