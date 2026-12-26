#import "OSPaneThumbnail.h"
#import "OSThumbnailWrapper.h"



@implementation OSThumbnailWrapper
@synthesize shouldLayoutSubviews = _shouldLayoutSubviews;


- (id)init{
	if (!(self = [super init]))
		return nil;

	self.shouldLayoutSubviews = true;

	return self;
}

- (void)layoutSubviews{
	if(!self.shouldLayoutSubviews)
		return;
	else
		[self forceLayoutSubviews];
}



- (void)forceLayoutSubviews{

	CGRect frame = CGRectZero;

	for(UIView *view in self.subviews){
		// A dragged card still occupies its original slot in the row.
        CGRect slot = view.frame;
        slot.origin.y = 0;
        frame = CGRectUnion(frame, slot);
	}

	CGPoint center = [[OSThumbnailView sharedInstance] center];
	center.y -= wrapperCenter;

	frame.origin.x = center.x - (frame.size.width / 2);
	frame.origin.y = center.y - (frame.size.height / 2);

	[self setFrame:frame];

}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event{
    for(UIView *view in self.subviews){
    	if([view isKindOfClass:[OSPaneThumbnail class]]){
    		if(CGRectContainsPoint([(OSPaneThumbnail*)view frame], point) || CGRectContainsPoint([(OSPaneThumbnail*)view convertRect:[[(OSPaneThumbnail*)view closebox] frame] toView:self], point)){
    			return true;
    		}
    	}
    }
    return [super pointInside:point withEvent:event];
}

@end







