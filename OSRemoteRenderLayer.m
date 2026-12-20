#import "OSRemoteRenderLayer.h"
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>


@implementation OSRemoteRenderLayer
@synthesize manager = _manager;

- (id)init{
	return [super init];
}

- (void)renderInContext:(CGContextRef)ctx{

    CGRect rect = (CGRect){CGPointZero, self.bounds.size};
    if (!ctx || CGRectIsEmpty(rect)) return;
    CGImageRef image = [self.manager createIOSurfaceForFrame:rect];
    if (!image) return;
    CGContextSaveGState(ctx);
    CGContextSetBlendMode(ctx, kCGBlendModeCopy);
    CGContextTranslateCTM(ctx, 0, rect.size.height);
    CGContextScaleCTM(ctx, 1, -1);
    CGContextDrawImage(ctx, rect, image);
    CGContextRestoreGState(ctx);
    CGImageRelease(image);
}

- (void)dealloc {
    [_manager release];
    [super dealloc];
}
@end