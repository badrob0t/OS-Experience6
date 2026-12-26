#import "OSESettings.h"
#import "OSEViewport.h"
#import "OSAppWindow.h"
#import "OSPaneModel.h"


@interface OSAppWindow ()
- (void)applyWindowOrientation;
- (void)appReady;
- (void)readWindowMode;
- (void)sizeApplied;
@end
static void viewportNotice(CFNotificationCenterRef c,void *observer,CFStringRef name,const void *object,CFDictionaryRef info) {
    OSAppWindow *window=(OSAppWindow *)observer;
    if (CFEqual(name,CFSTR(OSEModeChanged))) [window readWindowMode];
    else [window sizeApplied];
}

static void appReady(CFNotificationCenterRef c,void *observer,CFStringRef name,const void *object,CFDictionaryRef info) {
    [(OSAppWindow *)observer appReady];
}

@implementation OSAppWindow
@synthesize application = _application;
@synthesize appView = _appView;


- (void)appReady {
    uint64_t state=0;
    if (_leavingWindow || _readyToken<0 || notify_get_state(_readyToken,&state)!=NOTIFY_STATUS_OK) return;
    _statusInset=MIN(40,state&255);
    NSLog(@"OSEViewport inset=%d activated=%d orientation=%d",(int)_statusInset,!!(state&256),(int)self.application.statusBarOrientation);
    if (state&256) [self applyWindowOrientation];
    [self setNeedsLayout];
}
- (void)applyWindowOrientation {
    unsigned token=++_rotationRequest;
    _awaitingOrientation=NO;
    if (_leavingWindow || _orientationChoice==2 || !self.window) {
        [self setNeedsLayout];
        return;
    }
    int target=_orientationChoice==0?UIInterfaceOrientationPortrait:UIInterfaceOrientationLandscapeLeft;
    int current=self.application.statusBarOrientation;
    if (current==target || (_orientationChoice==1 && UIInterfaceOrientationIsLandscape(current))) {
        [self setNeedsLayout];
        return;
    }
    // Restore the unscaled view before UIKit changes its orientation.
    // A fixed-orientation app may ignore the request. Never retry indefinitely.
    _awaitingOrientation=YES;
    if (_requestedSize) {
        _requestedSize=0;
        _nativeSize=NO;
        OSESendSize(_sizeToken,OSEChannel(self.application.bundleIdentifier,NO),0);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if (token!=_rotationRequest || !self.window || _leavingWindow) return;
        [self.application rotateToInterfaceOrientation:target];
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,580*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if (token!=_rotationRequest || !self.window || _leavingWindow) return;
        _awaitingOrientation=NO;
        [self setNeedsLayout];
    });
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) { ++_rotationRequest; _awaitingOrientation=NO; return; }
    if (!self.application || _leavingWindow || ![self.superview isKindOfClass:[OSDesktopPane class]]) return;
    [self applyWindowOrientation];
}

- (void)readWindowMode {
    if (_leavingWindow) return;
    NSString *key=self.application.bundleIdentifier;
    int choice=OSEAppOrientation(key);
    if (choice!=_orientationChoice) {
        _orientationChoice=choice;
        [self applyWindowOrientation];
    }
    int mode=OSEAppMode(key);
    if (mode==_windowMode) return;
    if (mode && _sizeToken<0) {
        if (notify_register_check(OSEChannel(key,NO).UTF8String,&_sizeToken)!=NOTIFY_STATUS_OK) return;
        if (notify_register_check(OSEChannel(key,YES).UTF8String,&_ackToken)!=NOTIFY_STATUS_OK) {
            notify_cancel(_sizeToken); _sizeToken=-1; return;
        }
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),self,viewportNotice,
            (CFStringRef)OSEChannel(key,YES),NULL,CFNotificationSuspensionBehaviorDeliverImmediately);
    }
    _windowMode=mode;
    if (!mode && _requestedSize) {
        OSESendSize(_sizeToken,OSEChannel(key,NO),0);
        _requestedSize=0;
        _nativeSize=NO;
    }
    [self setNeedsLayout];
}
- (void)sizeApplied {
    uint64_t reply=0;
    if (_leavingWindow || !_requestedSize || notify_get_state(_ackToken,&reply)!=NOTIFY_STATUS_OK) return;
    unsigned reason=reply>>48;
    if ((reply & 0xffffffffffffULL)!=_requestedSize) return;
    BOOL changed=(_nativeSize!=(reason==0));
    _nativeSize=reason==0;
    if (_resizing && !changed) return;
    NSLog(@"OSEViewport %@ code=%u",_nativeSize?@"layout applied":@"scale fallback",reason);
    [self setNeedsLayout];
}
- (void)sendViewportSize {
    if (_leavingWindow || _awaitingOrientation || !_windowMode || self.appView.superview!=self) return;
    uint64_t target=OSEViewportSize(_windowMode,self.application.statusBarOrientation,
        self.bounds.size.width,self.bounds.size.height-self.windowBar.bounds.size.height);
    if (_requestedSize==target) return;
    _requestedSize=target;
    if (!target && _nativeSize) { _nativeSize=NO; [self setNeedsLayout]; }
    OSESendSize(_sizeToken,OSEChannel(self.application.bundleIdentifier,NO),target);
}
- (void)stopLiveResize {
    [_resizeLink invalidate];
    [_resizeLink release]; _resizeLink=nil;
    _resizing=NO;
}
- (void)resizeTick:(CADisplayLink *)link {
    if (!self.window || _leavingWindow || !_resizing) { [self stopLiveResize]; return; }
    [self sendViewportSize];
}
- (void)endViewport {
    [self stopLiveResize];
    if (_leavingWindow) return;
    _leavingWindow=YES;
    if (_readyToken>=0) notify_cancel(_readyToken);
    if (_windowToken>=0 && self.application) {
        OSESendSize(_windowToken,OSEWindowChannel(self.application.bundleIdentifier),0);
        notify_cancel(_windowToken);
        _windowToken=-1;
    }
    CFNotificationCenterRemoveEveryObserver(CFNotificationCenterGetDarwinNotifyCenter(),self);
    if (_requestedSize) OSESendSize(_sizeToken,OSEChannel(self.application.bundleIdentifier,NO),0);
    if (_sizeToken>=0) notify_cancel(_sizeToken);
    if (_ackToken>=0) notify_cancel(_ackToken);
    _nativeSize=NO;
}

- (id)initWithApplication:(SBApplication*)application{
	CGRect windowFrame = CGRectApplyAffineTransform([[UIScreen mainScreen] bounds], CGAffineTransformMakeScale(0.5, 0.5));

    int orientationChoice=OSEAppOrientation(application.bundleIdentifier);
    if (orientationChoice==1 || (orientationChoice==2 && UIInterfaceOrientationIsLandscape([application statusBarOrientation]))) {
		float width = windowFrame.size.width;
		windowFrame.size.width = windowFrame.size.height;
		windowFrame.size.height = width;
	}

	if (!(self = [super initWithFrame:windowFrame title:application.displayName]))
		return nil;

    _orientationChoice=orientationChoice;
    _statusInset=20;
    _readyToken=_windowToken=_sizeToken=_ackToken=-1;
	self.backgroundColor = [UIColor blackColor];

	windowFrame.size.height += self.windowBar.bounds.size.height;
	self.frame = windowFrame;

	if(UIInterfaceOrientationIsPortrait([UIApp statusBarOrientation]))
		self.center = CGPointMake([[UIScreen mainScreen] bounds].size.width / 2, [[UIScreen mainScreen] bounds].size.height / 2);
	else
		self.center = CGPointMake([[UIScreen mainScreen] bounds].size.height / 2, [[UIScreen mainScreen] bounds].size.width / 2);

	self.application = application;


	self.appView = [self.application contextHostViewForRequester:@"WindowManager" enableAndOrderFront:true];

    if (!self.appView) { [self release]; return nil; }
	CGRect frame = self.appView.frame;
	frame.origin.y += self.windowBar.bounds.size.height;

	self.appView.frame = frame;
	[self addSubview:self.appView];

	UILongPressGestureRecognizer *rotateRecognizer = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(expandButtonHeld:)];
	[self.expandButton.view addGestureRecognizer:rotateRecognizer];
	[rotateRecognizer release];
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),self,viewportNotice,
        CFSTR(OSEModeChanged),NULL,CFNotificationSuspensionBehaviorDeliverImmediately);
    if (notify_register_check(OSEReadyChannel(application.bundleIdentifier).UTF8String,&_readyToken)!=NOTIFY_STATUS_OK) _readyToken=-1;
    // An app launched from disk can take longer than the window animation.
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),self,appReady,
        (CFStringRef)OSEReadyChannel(application.bundleIdentifier),NULL,CFNotificationSuspensionBehaviorDeliverImmediately);
    NSString *channel=OSEWindowChannel(application.bundleIdentifier);
    if (notify_register_check(channel.UTF8String,&_windowToken)==NOTIFY_STATUS_OK)
        OSESendSize(_windowToken,channel,1);
    else _windowToken=-1;
    [self readWindowMode];


	return self;
}

- (void)applicationDidRotate{

    if (_windowMode || _leavingWindow) { [self setNeedsLayout]; return; }
	[self layoutSubviews];

	[UIView animateWithDuration:0.25 delay:0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{

		CGRect originalFrame = self.frame;
		CGRect frame = self.frame;

		if(frame.size.height < 200){
			frame.size.height = 200;
			frame.origin = originalFrame.origin;
		}

		if(UIDeviceOrientationIsPortrait([self.application statusBarOrientation])){
			frame.size.width = (UIScreen.mainScreen.bounds.size.width * (frame.size.height - self.windowBar.bounds.size.height)) / UIScreen.mainScreen.bounds.size.height;
		}else{
			frame.size.width = (UIScreen.mainScreen.bounds.size.height * (frame.size.height - self.windowBar.bounds.size.height)) / UIScreen.mainScreen.bounds.size.width;
		}

		self.frame = frame;

	}completion:^(BOOL finished){}];

}

- (void)expandButtonHeld:(UILongPressGestureRecognizer*)gesture{
	if([gesture state] == UIGestureRecognizerStateBegan){
		if(UIInterfaceOrientationIsPortrait([[self application] statusBarOrientation])){
			[[self application] rotateToInterfaceOrientation:UIInterfaceOrientationLandscapeLeft];
		}else{
			[[self application] rotateToInterfaceOrientation:UIInterfaceOrientationPortrait];
		}
	}
}

- (void)handleResizePanGesture:(UIPanGestureRecognizer*)gesture{

    _resizing=gesture.state==UIGestureRecognizerStateBegan || gesture.state==UIGestureRecognizerStateChanged;
    if (!_resizing) {
        [self stopLiveResize];
        [self sendViewportSize];
        [self setNeedsLayout];
        return;
    }
    if (_windowMode && !_resizeLink) {
        _resizeLink=[[CADisplayLink displayLinkWithTarget:self selector:@selector(resizeTick:)] retain];
        _resizeLink.frameInterval=2;
        [_resizeLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
	if([gesture state] == UIGestureRecognizerStateBegan){
		[[self delegate] window:self didRecieveResizePanGesture:gesture];
	}else if([gesture state] == UIGestureRecognizerStateChanged){
		CGRect originalFrame = self.frame;

		[[self delegate] window:self didRecieveResizePanGesture:gesture];

		CGRect frame = self.frame;

        if (_windowMode) {
            CGSize display=[UIScreen mainScreen].bounds.size;
            if (UIInterfaceOrientationIsLandscape(self.application.statusBarOrientation))
                display=CGSizeMake(display.height,display.width);
            frame.origin.x=self.resizeAnchor.x;
            frame.size.width=MIN(display.width,MAX(320,round(frame.size.width)));
            frame.size.height=MIN(display.height-_statusInset+40,MAX(280,round(frame.size.height)));
            frame.origin.y=MAX(20,self.resizeAnchor.y-frame.size.height);
            self.frame=frame;
            return;
        }
		if(frame.size.height < 200){
			frame.size.height = 200;
			frame.origin = originalFrame.origin;
		}

		if (UIDeviceOrientationIsPortrait([self.application statusBarOrientation])){
			frame.size.width = (UIScreen.mainScreen.bounds.size.width * (frame.size.height - self.windowBar.bounds.size.height)) / UIScreen.mainScreen.bounds.size.height;
		}else{
			frame.size.width = (UIScreen.mainScreen.bounds.size.height * (frame.size.height - self.windowBar.bounds.size.height)) / UIScreen.mainScreen.bounds.size.width;
		}

		self.frame = frame;
	}

}

- (void)expandButtonPressed{
    [self endViewport];
	[[self application] rotateToInterfaceOrientation:[UIApp statusBarOrientation]];
	
	CGAffineTransform appViewTransform = self.appView.transform;
  	OSAppPane *appPane = [[OSAppPane alloc] initWithDisplayIdentifier:[self.application bundleIdentifier]];
  	[self addSubview:self.appView];
  	self.appView.transform = appViewTransform;

  	CGPoint animationViewOrigin = [self convertPoint:self.appView.frame.origin toView:[[OSViewController sharedInstance] view]];
  	[[[OSViewController sharedInstance] view] addSubview:self.appView];

  	CGRect frame = self.appView.frame;
  	frame.origin = animationViewOrigin;
  	self.appView.frame = frame;

  	[[OSPaneModel sharedInstance] addPaneToBack:appPane];

  	self.windowBar.clipsToBounds = true;

  	frame = self.windowBar.frame;
  	frame.origin = [self convertPoint:self.windowBar.frame.origin toView:[[OSViewController sharedInstance] view]];
  	self.windowBar.frame = frame;
  	[self.windowBar layoutSubviews];
  	[[[OSViewController sharedInstance] view] addSubview:self.windowBar];

  	self.hidden = true;

  	[UIView animateWithDuration:OSESpeed() delay:0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{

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

  		self.appView.transform = CGAffineTransformMakeRotation(DegreesToRadians(appViewDegrees));
		CGRect frame = self.appView.frame;
		frame.origin = CGPointMake(0, 0);
		self.appView.frame = frame;

		frame = self.windowBar.frame;
		frame.size.width = self.appView.frame.size.width;
		frame.origin.x = 0;
		frame.origin.y = -self.windowBar.frame.size.height;
		self.windowBar.frame = frame;
		[self.windowBar layoutSubviews];

		//Scroll OSSlider
		CGRect bounds = [[OSSlider sharedInstance] bounds];
        bounds.origin.x = [[OSPaneModel sharedInstance] indexOfPane:appPane] * [[OSSlider sharedInstance] bounds].size.width;
        [[OSSlider sharedInstance] setBounds:bounds];
        [[OSSlider sharedInstance] updateDockPosition];
        [[OSThumbnailView sharedInstance] updateSelectedThumbnail];

  	}completion:^(BOOL finished){
		[appPane addSubview:self.appView];
		[appPane sendSubviewToBack:self.appView];
		[appPane release];
		[self.windowBar removeFromSuperview];
		OSDesktopPane *desktop = [[OSPaneModel sharedInstance] desktopPaneContainingWindow:self];
        if (desktop.activeWindow == self) desktop.activeWindow = nil;
        [desktop.windows removeObject:self];
		[self removeFromSuperview];
  	}];

}

- (void)layoutSubviews{
	[super layoutSubviews];

	if(!self.appView || self.appView.superview != self || CGRectIsEmpty(self.appView.bounds))
		return;

	int appViewDegrees = 0;

	switch([self.application statusBarOrientation]){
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


	self.appView.transform = CGAffineTransformRotate(CGAffineTransformIdentity, DegreesToRadians(appViewDegrees));

    if (!_resizing) [self sendViewportSize];
    self.clipsToBounds=_nativeSize;
    if (_nativeSize) {
        CGRect host=self.appView.frame;
        host.origin=CGPointMake(0,self.windowBar.bounds.size.height-_statusInset);
        self.appView.frame=host;
        return;
    }
    BOOL landscape=UIInterfaceOrientationIsLandscape(self.application.statusBarOrientation);
    CGFloat w=landscape?self.appView.bounds.size.height:self.appView.bounds.size.width;
    CGFloat h=landscape?self.appView.bounds.size.width:self.appView.bounds.size.height;
    CGFloat sx=self.bounds.size.width/w;
    CGFloat sy=(self.bounds.size.height-self.windowBar.bounds.size.height)/MAX(1,h-_statusInset);
    self.appView.transform=CGAffineTransformScale(self.appView.transform,landscape?sy:sx,landscape?sx:sy);
    CGRect frame=self.appView.frame;
    frame.origin=CGPointMake(0,self.windowBar.bounds.size.height-_statusInset*sy);
    self.appView.frame=frame;
}

- (void)stopButtonPressed{
	[self.application suspend];
}


- (void)dealloc {
    [self endViewport];
    [_application release];
    [_appView release];
    [super dealloc];
}
@end