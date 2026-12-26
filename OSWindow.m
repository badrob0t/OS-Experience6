#import "OSWindow.h"
#import "OverviewPolicy.h"
#import "OSViewController.h"
#import "missioncontrol/OSPaneThumbnail.h"


@interface OSWindow ()
@property(nonatomic, assign) UIPanGestureRecognizer *overviewDrag; // owned by the view
@end

@implementation OSWindow
@synthesize windowBar = _windowBar;
@synthesize delegate = _delegate;
@synthesize resizeAnchor = _resizeAnchor;
@synthesize grabPoint = _grabPoint;
@synthesize grabPointInSuperview = _grabPointInSuperview;
@synthesize expandButton = _expandButton;
@synthesize originBeforeGesture = _originBeforeGesture;
@synthesize originInDesktop = _originInDesktop;
@synthesize desktopPaneOffset = _desktopPaneOffset;
@synthesize maxScale = _maxScale;


- (id)initWithFrame:(CGRect)arg1 title:(NSString*)title{
	if (!(self = [super initWithFrame:arg1]))
		return nil;

	self.layer.masksToBounds = false;
	self.layer.shadowOffset = CGSizeMake(0, 0);
	self.layer.shadowRadius = 10;
	self.layer.shadowOpacity = 0.5;
	self.layer.shadowPath = [UIBezierPath bezierPathWithRect:self.bounds].CGPath;

	self.maxScale = 50;

	self.windowBar = [[[UIToolbar alloc] init] autorelease];
	self.windowBar.frame = CGRectMake(0, 0, self.frame.size.width, 40);
	self.windowBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;

	UIPanGestureRecognizer *panGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleMCPanGesture:)];
	panGesture.maximumNumberOfTouches = 1;
    panGesture.enabled = NO;
    self.overviewDrag = panGesture;
	[panGesture requireGestureRecognizerToFail:[[OSSlider sharedInstance] switcherDownGesture]];
	[panGesture requireGestureRecognizerToFail:[[OSSlider sharedInstance] switcherUpGesture]];
	[self addGestureRecognizer:panGesture];
	[panGesture release];

	NSMutableArray *items = [[NSMutableArray alloc] init];

	UIBarButtonItem *closeButton = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemStop target:self action:@selector(stopButtonPressed)];
	UIBarButtonItem *titleLabel = [[UIBarButtonItem alloc] initWithTitle:title style:UIBarButtonItemStylePlain target:nil action:nil];
	self.expandButton = [[[UIBarButtonItem alloc] initWithImage:[UIImage imageWithContentsOfFile:@"/Library/Application Support/OS Experience/167-1.png"] style:UIBarButtonItemStylePlain target:self action:@selector(expandButtonPressed)] autorelease];
	UIBarButtonItem *flexibleSpace1 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
	UIBarButtonItem *flexibleSpace2 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];

	[items addObject:closeButton];
	[items addObject:flexibleSpace1];
	[items addObject:titleLabel];
	[items addObject:flexibleSpace2];
	[items addObject:self.expandButton];


	[self.windowBar setItems:items animated:false];
	[self addSubview:self.windowBar];


	UIPanGestureRecognizer *panRecognizer = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanGesture:)];
	[titleLabel.view addGestureRecognizer:panRecognizer];

	UIView *gestureBackdrop = [[UIView alloc] initWithFrame:self.windowBar.frame];
	gestureBackdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	gestureBackdrop.backgroundColor = [UIColor whiteColor];
	gestureBackdrop.alpha = 0.05;
	[self.windowBar addSubview:gestureBackdrop];
	[self.windowBar sendSubviewToBack:gestureBackdrop];
	[self.windowBar sendSubviewToBack:titleLabel.view];
	[self.windowBar sendSubviewToBack:self.windowBar._backgroundView];

	[gestureBackdrop addGestureRecognizer:panRecognizer];

	[panRecognizer release];

	UIPanGestureRecognizer *resizePanRecognizer = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleResizePanGesture:)];
	[self.expandButton.view addGestureRecognizer:resizePanRecognizer];
	[resizePanRecognizer release];


	[titleLabel release];
    [gestureBackdrop release];
	[closeButton release];
	[flexibleSpace1 release];
	[flexibleSpace2 release];
	[items release];

	return self;
}

- (void)setOverviewDragEnabled:(BOOL)enabled {
    self.overviewDrag.enabled = enabled;
}

- (void)handleMCPanGesture:(UIPanGestureRecognizer*)gesture{
    OSViewController *controller = [OSViewController sharedInstance];
    if (!controller.missionControlActive || self.superview != controller.slider) return;
    if (gesture.state == UIGestureRecognizerStateCancelled) {
        self.transform = CGAffineTransformMakeScale(self.maxScale / 100, self.maxScale / 100);
        CGRect frame = self.frame;
        frame.origin = self.originBeforeGesture;
        self.frame = frame;
        [[OSThumbnailView sharedInstance] updatePressedThumbnails];
        return;
    }
	if(gesture.state == UIGestureRecognizerStateBegan){

		self.grabPoint = [gesture locationInView:self];
		self.grabPointInSuperview = [gesture locationInView:[self superview]];
		self.originBeforeGesture = self.frame.origin;

	}else if(gesture.state == UIGestureRecognizerStateChanged){
        CGPoint delta = [gesture translationInView:controller.slider];
        CGRect frame = self.frame;
        frame.origin = CGPointAdd(self.originBeforeGesture,delta);
        self.frame = frame;

		[[OSThumbnailView sharedInstance] updatePressedThumbnails];
	
	}else if(gesture.state == UIGestureRecognizerStateEnded){

        CGPoint delta = [gesture translationInView:controller.slider];
        CGPoint velocity = [gesture velocityInView:controller.slider];
        if (OSECloseSwipe(delta.x,delta.y,velocity.y,1,[self selectedThumbnailView] != nil)) {
            UIView *host = controller.slider;
            CGFloat top = CGRectGetMinY(host.bounds) - MAX(0,CGRectGetMinY(host.frame));
            CGPoint end = self.center;
            end.y -= MAX(0,CGRectGetMaxY(self.frame) - top + 32);
            [UIView animateWithDuration:0.19 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
                self.center = end;
            } completion:^(BOOL finished) {
                if (self.superview != host) return;
                if (finished) [self stopButtonPressed];
                else if (controller.missionControlActive) {
                    CGRect frame = self.frame;
                    frame.origin = self.originBeforeGesture;
                    self.frame = frame;
                }
            }];
            [[OSThumbnailView sharedInstance] updatePressedThumbnails];
            return;
        }
		if([self selectedThumbnailView] == nil){
			[UIView animateWithDuration:0.25 delay:0.0 options:UIViewAnimationOptionCurveEaseOut animations:^{
				self.transform = CGAffineTransformScale(CGAffineTransformIdentity, self.maxScale * 0.01, self.maxScale * 0.01);
				CGRect frame = self.frame;
				frame.origin = self.originBeforeGesture;
				[self setFrame:frame];
			}completion:^(BOOL finished){
			
			}];
			
			[[OSThumbnailView sharedInstance] updatePressedThumbnails];
		}else{
			if([[[self selectedThumbnailView] pane] isKindOfClass:[OSDesktopPane class]]){//If hovering over an OSPaneThumbnail
				OSPaneThumbnail *selectedThumbnail = [self selectedThumbnailView];
				OSPaneThumbnail *fromThumbnail = [[OSThumbnailView sharedInstance] thumbnailForPane:[[OSPaneModel sharedInstance] desktopPaneContainingWindow:self]];

				OSDesktopPane *toPane = (OSDesktopPane*)[[self selectedThumbnailView] pane];

				OSDesktopPane *fromPane = nil;
				for(OSDesktopPane *pane in [[OSPaneModel sharedInstance] panes]){
					if(![pane isKindOfClass:[OSDesktopPane class]])
						continue;
					if([pane.windows containsObject:self])
						fromPane = pane;
				}

				
				[UIView animateWithDuration:0.15 delay:0.0 options:UIViewAnimationOptionCurveEaseOut animations:^{
					[[selectedThumbnail shadowOverlayView] setAlpha:0.0];
				}completion:^(BOOL finished){
					[[self selectedThumbnailView] setPressed:false];
					[[selectedThumbnail shadowOverlayView] setAlpha:0.5];
					[[OSThumbnailView sharedInstance] updatePressedThumbnails];
				}];

				self.transform = CGAffineTransformScale(CGAffineTransformIdentity, self.maxScale * 0.01, self.maxScale * 0.01);
				CGRect frame = self.frame;
				frame.origin = [OSMCWindowLayoutManager convertPointFromSlider:self.originBeforeGesture toPane:fromPane];
				frame.origin = [OSMCWindowLayoutManager convertPointToSlider:frame.origin fromPane:toPane];
				[self setFrame:frame];

				[self switchToDesktopPane:toPane];

				[[OSSlider sharedInstance] bringSubviewToFront:self];

				[selectedThumbnail updateImage];
				[fromThumbnail updateImage];
			}
		}
		
	}
}

- (void)switchToDesktopPane:(OSDesktopPane*)pane{
	for(OSDesktopPane *desktopPane in [[OSPaneModel sharedInstance] panes]){
		if(![desktopPane isKindOfClass:[OSDesktopPane class]])
			continue;
		if([desktopPane.windows containsObject:self])
			[desktopPane.windows removeObject:self];
        if (desktopPane.activeWindow == self) desktopPane.activeWindow = nil;
	}
	[self setDelegate:pane];
	[pane.windows addObject:self];
}

- (OSPaneThumbnail*)selectedThumbnailView{
	CGPoint originInThumbnailWrapper = [[self superview] convertPoint:self.frame.origin toView:[[OSThumbnailView sharedInstance] wrapperView]];
		
	CGRect rectInWrapper = self.frame;
	rectInWrapper.origin = originInThumbnailWrapper;


	for(OSPaneThumbnail *thumbnail in [[[OSThumbnailView sharedInstance] wrapperView] subviews]){
		if(![thumbnail isKindOfClass:[OSPaneThumbnail class]] || ![[thumbnail pane] isKindOfClass:[OSDesktopPane class]])
			continue;
		if([[thumbnail pane] isKindOfClass:[OSDesktopPane class]])
			if([[(OSDesktopPane*)[thumbnail pane] windows] containsObject:self])
				continue;
		CGRect intersection = CGRectIntersection(thumbnail.frame, rectInWrapper);

		if(CGRectIsNull(intersection)){
			continue;
		}

		if (CGRectContainsPoint(thumbnail.frame, [self.superview convertPoint:self.center toView:[[OSThumbnailView sharedInstance] wrapperView]])) {
			return thumbnail;
		}
	}

	return nil;
}

- (void)dealloc{
	[_windowBar release];
	[_expandButton release];
	[super dealloc];
}

- (void)layoutSubviews{
	self.layer.shadowPath = [UIBezierPath bezierPathWithRect:self.bounds].CGPath;
}

- (void)handlePanGesture:(UIPanGestureRecognizer*)gesture{
	[self.delegate window:self didRecievePanGesture:gesture];
}

- (void)stopButtonPressed{

}

- (void)expandButtonPressed{

}

- (void)handleResizePanGesture:(UIPanGestureRecognizer*)gesture{
	[self.delegate window:self didRecieveResizePanGesture:gesture];
}

- (CGRect) CGRectFromCGPoints:(CGPoint)p1 p2:(CGPoint)p2{
	return CGRectMake(MIN(p1.x, p2.x), MIN(p1.y, p2.y), fabs(p1.x - p2.x), fabs(p1.y - p2.y));
}

@end