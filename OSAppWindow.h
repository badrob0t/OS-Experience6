#import "OSWindow.h"


@interface OSAppWindow : OSWindow{
	SBApplication *_application;
	SBHostWrapperView *_appView;
    int _sizeToken, _ackToken, _windowMode;
    uint64_t _requestedSize;
    CADisplayLink *_resizeLink;
    BOOL _nativeSize, _resizing, _leavingWindow;
}

@property (nonatomic, retain) SBApplication *application;
@property (nonatomic, retain) SBHostWrapperView *appView;

- (id)initWithApplication:(SBApplication*)application;
- (void)applicationDidRotate;
- (BOOL)usesAdaptiveLayout;


@end