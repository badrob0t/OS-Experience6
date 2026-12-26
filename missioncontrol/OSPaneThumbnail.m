#import "OSPaneThumbnail.h"
#import "OSThumbnailPlaceholder.h"




@interface OSPaneThumbnail ()
@property(nonatomic, assign) BOOL renderPending;
- (UIImage *)oseSnapshot;
@end

@implementation OSPaneThumbnail
@synthesize pane = _pane;
@synthesize label = _label;
@synthesize icon = _icon;
@synthesize grabPoint = _grabPoint;
@synthesize placeholder = _placeholder;
@synthesize selected = _selected;
@synthesize selectionView = _selectionView;
@synthesize imageView = _imageView;
@synthesize closebox = _closebox;
@synthesize closeboxVisible = _closeboxVisible;
@synthesize pressed = _pressed;
@synthesize shadowOverlayView = _shadowOverlayView;


- (id)initWithPane:(OSPane*)pane{
	CGRect frame = [[UIScreen mainScreen] bounds];

	if(![[OSThumbnailView sharedInstance] isPortrait]){
		float width = frame.size.width;
		frame.size.width = frame.size.height;
		frame.size.height = width;
	}

	frame = CGRectApplyAffineTransform(frame, CGAffineTransformScale(CGAffineTransformIdentity, 0.15, 0.15));

	if (!(self = [super initWithFrame:frame]))
		return nil;

	self.userInteractionEnabled = true;


	self.imageView = [[[UIImageView alloc] initWithFrame:self.frame] autorelease];
	self.imageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	self.imageView.layer.masksToBounds = NO;
	self.imageView.layer.shadowOffset = CGSizeMake(0, 0);
	self.imageView.layer.shadowRadius = 5;
	self.imageView.layer.shadowOpacity = 0.5;
	self.imageView.layer.shadowPath = [UIBezierPath bezierPathWithRect:self.imageView.bounds].CGPath;
	[self addSubview:self.imageView];


	self.pane = pane;
	self.imageView.image = [[[[OSThumbnailView sharedInstance] addDesktopButton] wallpaper] image];
	if (![[OSThumbnailView sharedInstance] isHidden]) [self updateImageAnimated:NO];


	if([self.pane isKindOfClass:[OSAppPane class]]){
		self.icon = [[[UIImageView alloc] init] autorelease];
		
		id source = [[objc_getClass("SBApplicationIcon") alloc] initWithApplication:[(OSAppPane*)self.pane application]];
        UIImage *icon = [source generateIconImage:2];
		self.icon.image = icon;
		[source release];

		float size = [[OSThumbnailView sharedInstance] isPortrait] ? self.frame.size.width : self.frame.size.height;
		self.icon.frame = CGRectMake(0, 0, size / 2, size / 2);
		self.icon.center = CGPointMake(self.center.x, self.frame.size.height - 18);
		self.icon.layer.shadowOffset = CGSizeMake(0, 0);
		self.icon.layer.shadowRadius = 10;
		self.icon.layer.shadowOpacity = 0.5;
		self.icon.layer.shouldRasterize = true;
		[self addSubview:self.icon];
	}




	self.label = [[[UILabel alloc] initWithFrame:CGRectMake(0, 0, self.frame.size.width, 20)] autorelease];
	self.label.center = self.center;
	self.label.backgroundColor = [UIColor clearColor];
	self.label.text = self.pane.name;
	self.label.textColor = [UIColor whiteColor];
	self.label.textAlignment = NSTextAlignmentCenter;
	self.label.shadowColor = [UIColor blackColor];
	self.label.layer.shouldRasterize = true;
	self.label.font = [UIFont boldSystemFontOfSize:15];
	self.label.adjustsFontSizeToFitWidth = false;

	[self addSubview:self.label];


	frame = self.imageView.frame;
	frame.size.width += 2;
	frame.size.height += 2;
	frame.origin.x = -1;
	frame.origin.y = -1;

	self.selectionView.frame = frame;
	self.selectionView = [[[UIView alloc] initWithFrame:frame] autorelease];
	self.selectionView.layer.borderColor = [UIColor whiteColor].CGColor;
	self.selectionView.layer.borderWidth = 1.0f;

	[self addSubview:self.selectionView];
	[self sendSubviewToBack:self.selectionView];

	self.placeholder = [[[OSThumbnailPlaceholder alloc] initWithPane:[self pane]] autorelease];

	self.closebox = [UIButton buttonWithType:UIButtonTypeCustom];
	self.closebox.frame = CGRectMake(0, 0, 30, 30);
	[self.closebox setImage:[UIImage imageWithContentsOfFile:@"/Library/Application Support/OS Experience/closebox.png"] forState:UIControlStateNormal];
	self.closebox.center = (CGPoint){0, 0};

	[self.closebox addTarget:self action:@selector(closeboxTapped) forControlEvents:UIControlEventTouchUpInside];

	[self setCloseboxVisible:false animated:false];

	[self addSubview:self.closebox];

	self.pressed = false;

	self.shadowOverlayView = [[[UIView alloc] initWithFrame:self.frame] autorelease];
	self.shadowOverlayView.autoresizingMask = UIViewAutoresizingFlexibleHeight | UIViewAutoresizingFlexibleWidth;
	self.shadowOverlayView.backgroundColor = [UIColor blackColor];
	self.shadowOverlayView.alpha = 0.5;
	self.shadowOverlayView.hidden = true;
	[self addSubview:self.shadowOverlayView];

	return self;

}

- (void)setCloseboxVisible:(BOOL)visible animated:(BOOL)animated{
	if(animated){

		if(visible){
			self.closebox.alpha = 0;
			self.closebox.hidden = false;
			self.closeboxVisible = true;
			[UIView animateWithDuration:0.15 delay:0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
				self.closebox.alpha = 1;
			}completion:^(BOOL finished){}];
		}else{
			self.closebox.alpha = 1;
			self.closeboxVisible = false;
			[UIView animateWithDuration:0.15 delay:0.0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
				self.closebox.alpha = 0;
			}completion:^(BOOL finished){
				self.closebox.hidden = true;
			}];
		}

	}else{
		if(visible){
			self.closebox.hidden = false;
			self.closebox.alpha = 1;
			self.closeboxVisible = true;
		}else{
			self.closebox.hidden = true;
			self.closebox.alpha = 0;
			self.closeboxVisible = false;
		}
	}
}

- (void)dealloc{
	[_pane release];
    [_label release];
	[_imageView release];
	[_selectionView release];
	[_placeholder release];
	[_closebox release];
	[_shadowOverlayView release];

	[_icon release];


	[super dealloc];
}

- (void)setSelected:(BOOL)selected{
	_selected = selected;

	if(selected){
		self.selectionView.hidden = false;
	}else{
		self.selectionView.hidden = true;
	}
}

- (void)closeboxTapped{
    OSPaneModel *model = [OSPaneModel sharedInstance];
    if (![model.panes containsObject:self.pane]) return;
    if ([self.pane isKindOfClass:[OSDesktopPane class]]) {
        if ([model desktopPaneCount] > 1) [model removePane:self.pane];
    }
	else if([self.pane isKindOfClass:[OSAppPane class]])
		[[(OSAppPane*)self.pane application] suspend];
}

- (void)layoutSubviews{

	self.icon.center = CGPointMake(self.bounds.size.width / 2, self.frame.size.height - 18);

	CGPoint labelOrigin = [[OSThumbnailView sharedInstance] convertPoint:CGPointMake(0, [[OSThumbnailView sharedInstance] frame].size.height) toView:self];
	CGPoint labelCenter;
	labelCenter.x = self.frame.size.width / 2;
	labelCenter.y = ((labelOrigin.y - self.frame.size.height) / 2) + self.frame.size.height;
	self.label.center = labelCenter;


	CGRect frame = self.imageView.frame;
	frame.size.width += 2;
	frame.size.height += 2;
	frame.origin.x = -1;
	frame.origin.y = -1;
	self.selectionView.frame = frame;
}

- (void)updateSize{
	CGRect frame = [[UIScreen mainScreen] bounds];

	if(![[OSThumbnailView sharedInstance] isPortrait]){
		float width = frame.size.width;
		frame.size.width = frame.size.height;
		frame.size.height = width;
	}

	frame = CGRectApplyAffineTransform(frame, CGAffineTransformScale(CGAffineTransformIdentity, 0.15, 0.15));
	frame.origin = self.frame.origin;
	self.frame = frame;

	self.imageView.layer.shadowPath = [UIBezierPath bezierPathWithRect:self.imageView.bounds].CGPath;
}

- (void)updateImage{
	[self updateImageAnimated:true];
}

- (void)updateImageAnimated:(BOOL)animated {
    if (self.renderPending || self.hidden || !self.imageView) return;
    self.renderPending = YES;
    // Wait for Mission Control to finish reparenting the windows.
    dispatch_async(dispatch_get_main_queue(), ^{
        self.renderPending = NO;
        if (!self.superview || self.hidden || [[OSThumbnailView sharedInstance] isHidden]) return;
        @autoreleasepool {
            UIImage *image = [self oseSnapshot];
            if (!image) return;
            if (animated && self.imageView.image) {
                [UIView transitionWithView:self.imageView duration:0.20
                    options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionBeginFromCurrentState
                    animations:^{ self.imageView.image = image; } completion:nil];
            } else {
                self.imageView.image = image;
            }
        }
    });
}

- (UIImage *)oseSnapshot {
    CGSize size = self.bounds.size;
    if (size.width <= 0 || size.height <= 0) return nil;
    BOOL app = [self.pane isKindOfClass:[OSAppPane class]];
    UIView *source = self.pane;
    CGFloat angle = 0;
    if (app) {
        source = [[objc_getClass("SBUIController") sharedInstance]
            systemGestureSnapshotWithIOSurfaceSnapshotOfApp:[(OSAppPane *)self.pane application] includeStatusBar:YES];
        switch ([UIApp statusBarOrientation]) {
            case UIInterfaceOrientationPortraitUpsideDown: angle = M_PI; break;
            case UIInterfaceOrientationLandscapeLeft: angle = M_PI_2; break;
            case UIInterfaceOrientationLandscapeRight: angle = -M_PI_2; break;
            default: break;
        }
    } else if (![self.pane isKindOfClass:[OSDesktopPane class]]) return nil;
    CGSize src = source.bounds.size;
    if (!source || src.width <= 0 || src.height <= 0) return nil;
    UIGraphicsBeginImageContextWithOptions(size, NO, [UIScreen mainScreen].scale);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) { UIGraphicsEndImageContext(); return nil; }
    if (app) {
        BOOL swap = fabs(angle) > 1 && fabs(angle) < 2;
        CGContextTranslateCTM(ctx, size.width/2, size.height/2);
        CGContextRotateCTM(ctx, angle);
        CGContextScaleCTM(ctx, (swap ? size.height : size.width)/src.width,
                               (swap ? size.width : size.height)/src.height);
        CGContextTranslateCTM(ctx, -src.width/2, -src.height/2);
    } else {
        CGContextScaleCTM(ctx, size.width/src.width, size.height/src.height);
    }
    [source.layer renderInContext:ctx];
    if (!app) {
        for (OSWindow *w in [(OSDesktopPane *)self.pane windows]) {
            if (w.superview == source) continue;
            CGContextSaveGState(ctx);
            CGContextTranslateCTM(ctx, w.originInDesktop.x, w.originInDesktop.y);
            [w.layer renderInContext:ctx];
            CGContextRestoreGState(ctx);
        }
    }
    UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return result;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event{
    if(CGRectContainsPoint(self.closebox.frame, point)){
		return self.closebox;
	}else{
		return [super hitTest:point withEvent:event];
	}
}

- (void)setPressed:(BOOL)pressed{
	_pressed = pressed;
	if(pressed){
		self.shadowOverlayView.hidden = false;
	}else{
		self.shadowOverlayView.hidden = true;
	}
}

- (BOOL)isPressed{
	return _pressed;
}

@end