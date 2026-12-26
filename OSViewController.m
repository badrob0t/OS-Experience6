#import "OSESettings.h"
#import "missioncontrol/OSPaneThumbnail.h"
#import "OSViewController.h"




#import "DockPolicy.h"
@interface OSViewController ()
@property(nonatomic,assign) BOOL oseAuto, oseRevealed;
@property(nonatomic,retain) UIView *oseEdge;
@property(nonatomic,assign) UITapGestureRecognizer *overviewTap;
@property(nonatomic,assign) BOOL movingDockIcon, dockTurning, keepDockVisible;
@property(nonatomic,retain) CADisplayLink *previewLink;
@property(nonatomic,retain) NSMutableArray *pendingPreviews;
@property(nonatomic,assign) CFTimeInterval entryTime, firstTick, setupDuration, ipcDuration;
@end
@implementation OSViewController
@synthesize slider = _slider;
@synthesize dock = _dock;
@synthesize iconContentView = _iconContentView;
@synthesize launchpadActive = _launchpadActive;
@synthesize launchpadAnimating = _launchpadAnimating;
@synthesize missionControlActive = _missionControlActive;
@synthesize missionControlAnimating = _missionControlAnimating;
@synthesize switcherBackgroundView = _switcherBackgroundView;
@synthesize pinchInGesture = _pinchInGesture;
@synthesize pinchOutGesture = _pinchOutGesture;



+ (id)sharedInstance{
    static OSViewController *_sharedController;

    if (_sharedController == nil)
    {
        _sharedController = [[self alloc] init];
    }

    return _sharedController;
}


- (id)init{
    if (!(self = [super init]))
        return nil;

    self.pinchInGesture = [[[OSPinchGestureRecognizer alloc] initWithTarget:self action:@selector(handlePinchGesture:)] autorelease];
    self.pinchInGesture.minimumNumberOfTouches = 5;
    self.pinchInGesture.type = OSPinchGestureRecognizerTypeInwards;


    self.pinchOutGesture = [[[OSPinchGestureRecognizer alloc] initWithTarget:self action:@selector(handlePinchGesture:)] autorelease];
    self.pinchOutGesture.minimumNumberOfTouches = 5;
    self.pinchOutGesture.type = OSPinchGestureRecognizerTypeOutwards;

    return self;
}


static void OSEPrefsChanged(CFNotificationCenterRef center,void *observer,CFStringRef name,const void *object,CFDictionaryRef info) {
    [(OSViewController *)observer performSelectorOnMainThread:@selector(oseReadDock) withObject:nil waitUntilDone:NO];
}

- (void)oseReadDock {
    self.oseAuto = OSEValue(@"AUTO_HIDE_DOCK",1,0,1)!=0;
    self.oseRevealed = NO;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(oseDismiss) object:nil];
    self.oseEdge.hidden=YES;
    [self.slider updateDockPosition];
}

- (void)osePickDesktop:(UITapGestureRecognizer *)tap {
    if (!self.missionControlActive || self.missionControlAnimating || self.launchpadActive ||
        tap.state!=UIGestureRecognizerStateRecognized || self.slider.dragging || self.slider.decelerating) return;
    if (self.slider.currentPane) [self setMissionControlActive:NO animated:YES];
}
- (BOOL)oseBeginDockRotation {
    if (!self.dockTurning) {
        self.keepDockVisible=self.launchpadActive || self.missionControlActive || self.movingDockIcon ||
            (self.oseAuto ? self.oseRevealed : self.slider.currentPane.showsDock);
        self.dockTurning=YES;
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(oseDismiss) object:nil];
    }
    return self.keepDockVisible;
}
- (void)oseEndDockRotation {
    self.dockTurning=NO;
    if (self.dock.superview==self.view) [self.slider updateDockPosition];
    if (self.oseAuto && self.oseRevealed && !self.movingDockIcon) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(oseDismiss) object:nil];
        [self performSelector:@selector(oseDismiss) withObject:nil afterDelay:3.0];
    }
}
- (void)oseMovingDockIcon:(BOOL)moving {
    if (self.movingDockIcon==moving) return;
    self.movingDockIcon=moving;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(oseDismiss) object:nil];
    if (!moving && self.oseAuto && self.oseRevealed)
        [self performSelector:@selector(oseDismiss) withObject:nil afterDelay:3.0];
}

- (void)oseDismiss {
    if (self.movingDockIcon || self.dockTurning) return;
    self.oseRevealed=NO;
    [UIView animateWithDuration:0.23 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseIn
        animations:^{ [self.slider updateDockPosition]; } completion:nil];
}

- (void)oseSwipe:(UIPanGestureRecognizer *)pan {
    if (pan.state!=UIGestureRecognizerStateEnded || !self.oseAuto || self.launchpadActive || self.missionControlActive || !self.slider.currentPane.showsDock) return;
    CGPoint delta=[pan translationInView:self.view];
    if(!OSEUp(delta.x,delta.y)) return;
    self.oseRevealed=YES;
    [self.view bringSubviewToFront:self.dock];
    [UIView animateWithDuration:0.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionCurveEaseOut
        animations:^{ [self setDockPercentage:0]; } completion:nil];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(oseDismiss) object:nil];
    [self performSelector:@selector(oseDismiss) withObject:nil afterDelay:3.0];
}

- (void)oseInstallDock {
    CGRect b=self.view.bounds;
    UIView *edge=[[UIView alloc] initWithFrame:CGRectMake(0,b.size.height-12,b.size.width,12)];
    edge.backgroundColor=[UIColor clearColor];
    edge.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleTopMargin;
    edge.hidden=YES;
    UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(oseSwipe:)];
    pan.maximumNumberOfTouches=1;
    [edge addGestureRecognizer:pan];
    [pan release];
    self.oseEdge=edge;
    [self.view addSubview:edge];
    [edge release];
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),self,OSEPrefsChanged,CFSTR("com.eswick.osexperience.dock"),NULL,CFNotificationSuspensionBehaviorDeliverImmediately);
    [self oseReadDock];
}

- (BOOL)oseUsesAutomaticDock { return self.oseAuto && self.dock; }

- (void)setDockPercentage:(float)percentage{
    if (self.dockTurning && self.dock.superview==self.view) {
        CGRect frame=self.dock.frame;
        CGSize bounds=self.view.bounds.size;
        frame.origin.y=OSEDockTop(bounds.width,bounds.height,frame.size.height,self.keepDockVisible,YES);
        if (!CGRectEqualToRect(frame,self.dock.frame)) self.dock.frame=frame;
        return;
    }
    if (self.oseAuto && self.dock) {
        OSEDockMode mode=OSEMode(1,self.launchpadActive || self.missionControlActive,self.slider.currentPane.showsDock,self.oseRevealed);
        if (self.oseEdge.hidden != (mode!=OSEHidden)) self.oseEdge.hidden=(mode!=OSEHidden);
        if(mode!=OSERevealed) self.oseRevealed=NO;
        if(self.dock.superview!=self.view) return;
        CGRect r=self.dock.frame;
        r.origin.y=OSEDockTop(self.view.bounds.size.width,self.view.bounds.size.height,r.size.height,mode==OSEOverview || mode==OSERevealed,NO);
        if (!CGRectEqualToRect(self.dock.frame,r)) self.dock.frame=r;
        return;
    }


    if((self.launchpadIsActive && !self.launchpadIsAnimating) || (self.missionControlIsActive && !self.missionControlIsAnimating))
        return;

    BOOL isPortrait = false;

    if([[UIApplication sharedApplication] statusBarOrientation] == UIInterfaceOrientationPortrait || [[UIApplication sharedApplication] statusBarOrientation] == UIInterfaceOrientationPortraitUpsideDown){
        isPortrait = true;
    }


    CGRect dockFrame = self.dock.frame;

    float dockShownY = (isPortrait ? self.view.frame.size.height : self.view.frame.size.width) - dockFrame.size.height;

    dockFrame.origin.y = dockShownY + (percentage * dockFrame.size.height);

    [self.dock setFrame:dockFrame];
}


/*----- Mission Control -------*/

- (void)setMissionControlActive:(BOOL)active{
    _missionControlActive = active;
    if (!active) self.overviewTap.enabled=NO;
    CFTimeInterval start=CACurrentMediaTime();

    CPDistributedMessagingCenter *messagingCenter;
    messagingCenter = [CPDistributedMessagingCenter centerNamed:@"com.eswick.osexperience.backboardserver"];

    if(active){
        [messagingCenter sendMessageName:@"setMissionControlActivated" userInfo:nil];
        self.ipcDuration=CACurrentMediaTime()-start;
    }else{
        [messagingCenter sendMessageName:@"setMissionControlDeactivated" userInfo:nil];
    }
}

- (void)stopPreviewPass {
    [self.previewLink invalidate];
    self.previewLink=nil;
    self.pendingPreviews=nil;
}
- (void)previewTick:(CADisplayLink *)link {
    if (link!=self.previewLink) return;
    if (!self.missionControlActive || self.launchpadActive ||
        [[objc_getClass("SBAwayController") sharedAwayController] isLocked]) {
        [self stopPreviewPass];
        return;
    }
    // Leave the initial animation transaction free of image rendering.
    if (!self.firstTick) {
        self.firstTick=CACurrentMediaTime()-self.entryTime;
        return;
    }
    OSPaneThumbnail *thumb=self.pendingPreviews.lastObject;
    if (thumb && thumb.superview && !thumb.swipeClosing) [thumb updateImageAnimated:NO];
    if (thumb) [self.pendingPreviews removeLastObject];
    if (!self.pendingPreviews.count) [self stopPreviewPass];
}
- (void)beginPreviewPass {
    NSMutableArray *queue=[NSMutableArray array];
    OSPane *current=self.slider.currentPane;
    for (OSPaneThumbnail *thumb in [[[OSThumbnailView sharedInstance] wrapperView] subviews]) {
        if (![thumb isKindOfClass:[OSPaneThumbnail class]] || thumb.hidden) continue;
        if (thumb.pane==current) [queue addObject:thumb];
        else [queue insertObject:thumb atIndex:0];
    }
    if (!queue.count) return;
    self.pendingPreviews=queue;
    self.previewLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(previewTick:)];
    [self.previewLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

- (void)oseClearPreviews {
    if (self.missionControlActive) return;
    for (OSPaneThumbnail *thumb in [[[OSThumbnailView sharedInstance] wrapperView] subviews]) {
        if ([thumb isKindOfClass:[OSPaneThumbnail class]]) thumb.imageView.image = nil;
    }
}

- (void)oseRefresh {
    if (!self.missionControlIsActive || !OSEValue(@"LIVE_PREVIEWS",0,0,1)) return;
    if (self.launchpadActive || [[objc_getClass("SBAwayController") sharedAwayController] isLocked]) return;
    for (OSPaneThumbnail *t in [[[OSThumbnailView sharedInstance] wrapperView] subviews]) {
        if ([t isKindOfClass:[OSPaneThumbnail class]] && [t.pane isKindOfClass:[OSAppPane class]]) {
            @autoreleasepool { [t updateImageAnimated:NO]; }
        }
    }
    [self performSelector:@selector(oseRefresh) withObject:nil afterDelay:1.0];
}
- (void)setMissionControlActive:(BOOL)active animated:(BOOL)animated{
    if (self.missionControlAnimating || active == self.missionControlActive) return;
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(oseRefresh) object:nil];
    [self stopPreviewPass];
    if(active){
        self.entryTime=CACurrentMediaTime();
        self.firstTick=0;
        [self beginPreviewPass];
        if (OSEValue(@"LIVE_PREVIEWS",0,0,1))
            [self performSelector:@selector(oseRefresh) withObject:nil afterDelay:1.0];
        [[UIApplication sharedApplication] setStatusBarHidden:true withAnimation:true];

        self.switcherBackgroundView.hidden = false;
        

        [[OSThumbnailView sharedInstance] setHidden:false];

        [[OSSlider sharedInstance] setBounces:NO];
        [[[OSSlider sharedInstance] panGestureRecognizer] setMinimumNumberOfTouches:1];

        if(animated){

            self.missionControlAnimating = true;
            self.missionControlActive = true;

            CGRect frame = [[OSSlider sharedInstance] frame];
            frame.origin.y = [[OSThumbnailView sharedInstance] frame].size.height;
            [[OSSlider sharedInstance] setFrame:frame];

            for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
                CGRect frame = pane.frame;
                frame.origin.y = 0 - [[OSThumbnailView sharedInstance] frame].size.height;
                [pane setFrame:frame];
            }

            for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
                [pane missionControlWillActivate];
            }

            [UIView animateWithDuration:0.25 delay:0.0 options: UIViewAnimationOptionCurveEaseOut animations:^{
                [self setDockPercentage:0.0];

                for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
                    pane.transform = CGAffineTransformScale(CGAffineTransformIdentity, 0.5, 0.5);
                    pane.userInteractionEnabled = false;
                }

                [OSMCWindowLayoutManager layoutWindows];

            } completion:^(BOOL finished){
                self.missionControlAnimating = false;
                self.overviewTap.enabled=self.missionControlActive;
                [self.view insertSubview:[OSThumbnailView sharedInstance] belowSubview:self.slider];
                NSLog(@"OSEOverview ipc=%.1f setup=%.1f tick=%.1f total=%.1f ms",
                    self.ipcDuration*1000,self.setupDuration*1000,self.firstTick*1000,
                    (CACurrentMediaTime()-self.entryTime)*1000);
            }];
            self.setupDuration=CACurrentMediaTime()-self.entryTime;


        }else{
            self.missionControlActive = true;
            self.overviewTap.enabled=YES;

            CGRect frame = [[OSSlider sharedInstance] frame];
            frame.origin.y = [[OSThumbnailView sharedInstance] frame].size.height;
            [[OSSlider sharedInstance] setFrame:frame];

            for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
                CGRect frame = pane.frame;
                frame.origin.y = 0 - [[OSThumbnailView sharedInstance] frame].size.height;
                [pane setFrame:frame];
            }

            for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
                [pane missionControlWillActivate];
            }

            [self setDockPercentage:0.0];

            for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
                pane.transform = CGAffineTransformScale(CGAffineTransformIdentity, 0.5, 0.5);
                pane.userInteractionEnabled = false;
            }

            [OSMCWindowLayoutManager layoutWindows];

            [self.view insertSubview:[OSThumbnailView sharedInstance] belowSubview:self.slider];
        }
    }else{
        [self.view insertSubview:[OSThumbnailView sharedInstance] belowSubview:self.slider];
        [[OSSlider sharedInstance] setBounces:YES];
        [[[OSSlider sharedInstance] panGestureRecognizer] setMinimumNumberOfTouches:4];

        if(animated){

            self.missionControlAnimating = true;
            self.missionControlActive = false;

            [UIView animateWithDuration:0.25 delay:0.0 options: UIViewAnimationOptionCurveEaseInOut animations:^{
                for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
                    pane.transform = CGAffineTransformScale(CGAffineTransformIdentity, 1.0, 1.0);
                    pane.userInteractionEnabled = true;

                    CGRect frame = [pane frame];
                    frame.origin.y = 0;
                    [pane setFrame:frame];

                    frame = [[OSSlider sharedInstance] frame];
                    frame.origin.y = 0;
                    [[OSSlider sharedInstance] setFrame:frame];

                    [pane missionControlWillDeactivate];
                }
                [[OSSlider sharedInstance] updateDockPosition];

            } completion:^(BOOL finished){
                for(OSDesktopPane *desktopPane in [[OSPaneModel sharedInstance] panes]){
                    if(![desktopPane isKindOfClass:[OSDesktopPane class]])
                        continue;
                    [desktopPane missionControlDidDeactivate];
                }
                self.switcherBackgroundView.hidden = true;
                [[OSThumbnailView sharedInstance] setHidden:true];
            [self oseClearPreviews];
                self.missionControlAnimating = false;
            }];


        }else{
            self.missionControlActive = false;

            for(OSPane *pane in [[OSPaneModel sharedInstance] panes]){
                pane.transform = CGAffineTransformScale(CGAffineTransformIdentity, 1.0, 1.0);
                pane.userInteractionEnabled = true;

                CGRect frame = [pane frame];
                frame.origin.y = 0;
                [pane setFrame:frame];

                frame = [[OSSlider sharedInstance] frame];
                frame.origin.y = 0;
                [[OSSlider sharedInstance] setFrame:frame];

                [pane missionControlWillDeactivate];
            }
            [[OSSlider sharedInstance] updateDockPosition];

            for(OSDesktopPane *desktopPane in [[OSPaneModel sharedInstance] panes]){
                if(![desktopPane isKindOfClass:[OSDesktopPane class]])
                    continue;
                [desktopPane missionControlDidDeactivate];
            }

            self.switcherBackgroundView.hidden = true;
            [[OSThumbnailView sharedInstance] setHidden:true];
            [self oseClearPreviews];
        }


    }

}

- (CGRect)missionControlWindowConstraints{
    CGRect area = [[UIScreen mainScreen] bounds];

    if(!UIInterfaceOrientationIsPortrait([UIApp statusBarOrientation])){
        float width = area.size.width;
        area.size.width = area.size.height;
        area.size.height = width;
    }

    area = CGRectApplyAffineTransform(area, CGAffineTransformScale(CGAffineTransformIdentity, 0.95, 1));

    area.origin.y = [[OSThumbnailView sharedInstance] frame].size.height + windowConstraintsTopMargin;
    area.size.height = self.dock.frame.origin.y - area.origin.y - windowConstraintsBottomMargin;


    CGPoint center = self.view.center;
    if(!UIInterfaceOrientationIsPortrait([UIApp statusBarOrientation])){
        float x = center.x;
        center.x = center.y;
        center.y = x;
    }

    area.origin = CGPointMake(center.x - area.size.width / 2, area.origin.y);


    return area;
}

/*------------------------------*/


-(void)loadView{
	self.view = [[[UIView alloc] initWithFrame:[[UIScreen mainScreen] bounds]] autorelease];

    self.switcherBackgroundView = [[[OSSwitcherBackgroundView alloc] initWithFrame:[[UIScreen mainScreen] bounds]] autorelease];
    self.switcherBackgroundView.hidden = true;
    [self.view addSubview:self.switcherBackgroundView];


    [self.view addSubview:[OSThumbnailView sharedInstance]];


	self.slider = [OSSlider sharedInstance];
	[self.view addSubview:self.slider];
    UITapGestureRecognizer *pick=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(osePickDesktop:)];
    pick.enabled=NO;
    pick.cancelsTouchesInView=NO;
    [self.slider addGestureRecognizer:pick];
    self.overviewTap=pick;
    [pick release];

	OSDesktopPane *desktopPane = [[OSDesktopPane alloc] init];
    [[OSPaneModel sharedInstance] addPaneToBack:desktopPane];
    [desktopPane release];



    [self.view addGestureRecognizer:self.pinchInGesture];
    [self.view addGestureRecognizer:self.pinchOutGesture];


	self.iconContentView = [[[OSIconContentView alloc] init] autorelease];
	self.iconContentView.alpha = 0.0f;


    UIView *stockWallpaperView = [[[objc_getClass("SBUIController") sharedInstance] wallpaperView] superview];
    stockWallpaperView.hidden = true;
    stockWallpaperView.alpha = 0.0f;
    [self.iconContentView addSubview:stockWallpaperView];


	[self.view addSubview:self.iconContentView];
	self.launchpadActive = false;


	self.dock = [[objc_getClass("SBIconController") sharedInstance] dock];
	CGRect dockFrame = self.dock.frame;
	dockFrame.origin.y = [[UIScreen mainScreen] bounds].size.height - dockFrame.size.height;
	[self.dock setFrame:dockFrame];
	[self.view addSubview:self.dock];


    self.missionControlAnimating = false;
    self.missionControlActive = false;
    [self oseInstallDock];

}

-(void)handlePinchGesture:(OSPinchGestureRecognizer*)gesture{

    if(gesture.state == UIGestureRecognizerStateRecognized){
        if(gesture.type == OSPinchGestureRecognizerTypeInwards){
            if(!self.launchpadIsActive)
                [self setLaunchpadActive:true animated:true];
        }else if(gesture.type == OSPinchGestureRecognizerTypeOutwards){
            if(self.launchpadIsActive)
                [self setLaunchpadActive:false animated:true];
        }
    }

}


- (void)menuButtonPressed{

	if(self.launchpadIsActive){
		[self setLaunchpadActive:false animated:true];
	}else{
		[self setLaunchpadActive:true animated:true];
	}

}


-(void)animateIconLaunch:(SBIconView*)iconView{

	UIImageView *launchZoomView = [[UIImageView alloc] init];
	launchZoomView.image = [[iconView iconImageView] image];

	CGRect zoomViewFrame;
	zoomViewFrame.origin = [iconView convertPoint:iconView.bounds.origin toView:self.view];
	zoomViewFrame.size = launchZoomView.image.size;

	[launchZoomView setFrame:zoomViewFrame];


	[self.view addSubview:launchZoomView];


	[UIView animateWithDuration:0.25 delay:0.0 options: UIViewAnimationOptionCurveEaseInOut animations:^{
        launchZoomView.transform = CGAffineTransformScale(CGAffineTransformIdentity, 2.0f, 2.0f);
        launchZoomView.alpha = 0.0f;
    }completion:^(BOOL finished){
    	[launchZoomView removeFromSuperview];
    	[launchZoomView release];
    }];

}



- (void)deactivateLaunchpadWithIconView:(SBIconView*)iconView{
    if(![iconView isInDock])
	   [self animateIconLaunch:iconView];

	[self setLaunchpadActive:false animated:true];
}


-(void)setLaunchpadActive:(BOOL)activated animated:(BOOL)animated{



	if(activated){
		[self.iconContentView prepareForDisplay];

        if([[objc_getClass("SBIconController") sharedInstance] isShowingSearch])
            [[objc_getClass("SBIconController") sharedInstance] _showSearchKeyboardIfNecessary:true];

		if(animated){

			if(self.launchpadIsAnimating)
				return;

			self.iconContentView.alpha = 0.0f;
        	self.iconContentView.contentView.transform = CGAffineTransformScale(CGAffineTransformIdentity, 0.90f, 0.90f);

            self.launchpadAnimating = true;
            self.launchpadActive = true;

        	[UIView animateWithDuration:0.25 delay:0.0 options: UIViewAnimationOptionCurveEaseInOut animations:^{

                [self setDockPercentage:0.0];
                self.iconContentView.contentView.transform = CGAffineTransformScale(CGAffineTransformIdentity, 1, 1);
                self.iconContentView.alpha = 1.0f;

            } completion:^(BOOL finished){
                self.launchpadAnimating = false;
                [[[objc_getClass("SBIconController") sharedInstance] contentView] addSubview:[[OSViewController sharedInstance] dock]];
                [(SpringBoard*)UIApp clearMenuButtonTimer];
            }];


    	}else{
            self.launchpadActive = true;
            [self setDockPercentage:0.0];
            self.iconContentView.alpha = 1.0f;
            [[[objc_getClass("SBIconController") sharedInstance] contentView] addSubview:[[OSViewController sharedInstance] dock]];

   
    	}

	}else{
        [[objc_getClass("SBIconController") sharedInstance] _showSearchKeyboardIfNecessary:false];


		if(animated){

			if(self.launchpadIsAnimating)
				return;
            self.launchpadAnimating = true;
            self.launchpadActive = false;

            [[[OSViewController sharedInstance] view] addSubview:[[OSViewController sharedInstance] dock]];

			self.iconContentView.alpha = 1.0f;
        	self.iconContentView.contentView.transform = CGAffineTransformScale(CGAffineTransformIdentity, 1.0f, 1.0f);

        	[UIView animateWithDuration:0.25 delay:0.0 options: UIViewAnimationOptionCurveEaseInOut animations:^{
                [[OSSlider sharedInstance] updateDockPosition];
                self.iconContentView.contentView.transform = CGAffineTransformScale(CGAffineTransformIdentity, 0.90f, 0.90f);
                self.iconContentView.alpha = 0.0f;
            } completion:^(BOOL finished){
                self.iconContentView.contentView.transform = CGAffineTransformScale(CGAffineTransformIdentity, 1.0f, 1.0f);
                self.launchpadAnimating = false;
                [(SpringBoard*)UIApp clearMenuButtonTimer];
            }];


    	}else{
    		self.iconContentView.alpha = 0.0f;
    		self.launchpadActive = false;
            [self.view addSubview:self.dock];
            [self.slider updateDockPosition];
    	}

	}
}

-(BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)interfaceOrientation{
	return true;
}





-(void)dealloc{
    CFNotificationCenterRemoveObserver(CFNotificationCenterGetDarwinNotifyCenter(),self,CFSTR("com.eswick.osexperience.dock"),NULL);
    [self stopPreviewPass];
    [_oseEdge release];
    [_slider release];
    [_dock release];
    [_iconContentView release];
    [_switcherBackgroundView release];
    [_pinchInGesture release];
    [_pinchOutGesture release];
    [super dealloc];
}


@end