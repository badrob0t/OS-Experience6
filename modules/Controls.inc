// Use the artwork already installed by SpringBoard. No bundled Apple assets.
@interface NSObject (OSEControlsAPI)
+ (id)sharedBrightnessController;
- (void)setBrightnessLevel:(float)level;
- (BOOL)togglePlayPause;
- (BOOL)changeTrack:(int)direction;
- (BOOL)isPlaying;
- (void)lock;
- (void)unlock;
@end

static UIImage *switcherArt(NSString *name) {
    UIImage *image=[UIImage imageNamed:name];
    if (image) return image;
    for (NSString *suffix in @[@"@2x~ipad.png",@"@2x.png",@"~ipad.png",@".png"]) {
        NSString *file=[name stringByAppendingString:suffix];
        NSString *path=[[[NSBundle mainBundle] bundlePath] stringByAppendingPathComponent:file];
        image=[UIImage imageWithContentsOfFile:path];
        if (image) return image;
    }
    return nil;
}

@interface OSESwitcherControls : UIView {
    UIButton *rotation, *previous, *play, *next;
    UISlider *brightness, *volume;
    UIImageView *sun, *speaker;
    id media, orientation, backlight;
    BOOL playing, locked, updated;
}
- (void)refresh;
@end

@implementation OSESwitcherControls
- (void)setArt:(NSString *)name button:(UIButton *)button {
    [button setImage:switcherArt(name) forState:UIControlStateNormal];
    if ([name hasPrefix:@"MC"])
        [button setImage:switcherArt([name stringByAppendingString:@"_p"]) forState:UIControlStateHighlighted];
}
- (UIButton *)button:(NSString *)name title:(NSString *)title {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];
    b.accessibilityLabel=title;
    b.adjustsImageWhenHighlighted=![name hasPrefix:@"MC"];
    [self setArt:name button:b];
    [b addTarget:self action:@selector(pressed:) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:b];
    return b;
}
- (id)initWithFrame:(CGRect)frame {
    if (!(self=[super initWithFrame:frame])) return nil;
    self.opaque=NO;
    self.backgroundColor=[UIColor clearColor];
    Class m=NSClassFromString(@"SBMediaController");
    Class o=NSClassFromString(@"SBOrientationLockManager");
    Class b=NSClassFromString(@"SBBrightnessController");
    Class s=NSClassFromString(@"SBAppSwitcherSlider");
    Class v=NSClassFromString(@"SBAppSwitcherVolumeSlider");
    if (![m respondsToSelector:@selector(sharedInstance)] || ![o respondsToSelector:@selector(sharedInstance)] ||
        ![b respondsToSelector:@selector(sharedBrightnessController)] ||
        !signature(m,@selector(changeTrack:),"c12@0:4i8") || !signature(m,@selector(togglePlayPause),"c8@0:4") ||
        !signature(m,@selector(isPlaying),"c8@0:4") || !signature(o,@selector(isLocked),"c8@0:4") ||
        !signature(o,@selector(lock),"v8@0:4") || !signature(o,@selector(unlock),"v8@0:4") ||
        !signature(b,@selector(setBrightnessLevel:),"v12@0:4f8") ||
        ![s isSubclassOfClass:[UISlider class]] || ![v isSubclassOfClass:[UISlider class]]) {
        NSLog(@"OSESide controls unavailable"); [self release];return nil;
    }
    media=[m sharedInstance]; orientation=[o sharedInstance]; backlight=[b sharedBrightnessController];
    rotation=[self button:@"RotationUnlockButton" title:@"Блокировка поворота"];
    previous=[self button:@"MCPrev" title:@"Предыдущий трек"];
    play=[self button:@"MCPlay" title:@"Воспроизвести"];
    next=[self button:@"MCNext" title:@"Следующий трек"];
    sun=[[[UIImageView alloc] initWithImage:switcherArt(@"SwitcherBrightnessIcon")] autorelease];
    speaker=[[[UIImageView alloc] initWithImage:switcherArt(@"SwitcherVolumeIcon")] autorelease];
    [self addSubview:sun];[self addSubview:speaker];
    CGRect track=CGRectMake(0,0,175,44);
    brightness=[[[s alloc] initWithFrame:track] autorelease];
    volume=[[[v alloc] initWithFrame:track] autorelease];
    if (!media || !orientation || !backlight || !volume || !brightness ||
        !rotation.currentImage || !play.currentImage || !next.currentImage || !previous.currentImage ||
        !sun.image || !speaker.image) {
        NSLog(@"OSESide controls missing resources"); [self release];return nil;
    }
    brightness.accessibilityLabel=@"Яркость";
    volume.accessibilityLabel=@"Громкость";
    [brightness addTarget:self action:@selector(dim:) forControlEvents:UIControlEventValueChanged];
    [self addSubview:brightness];
    // SBAppSwitcherVolumeSlider is an MPVolumeSlider. It owns route and volume updates.
    [self addSubview:volume];
    for (NSString *name in @[@"SBMediaNowPlayingChangedNotification",@"SBMediaNowPlayingAppChangedNotification",
                             @"SBOrientationLockChangedNotification",UIScreenBrightnessDidChangeNotification]) {
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(changed:) name:name object:nil];
    }
    [self refresh];
    return self;
}
- (void)refresh {
    if (!unlocked()) return;
    BOOL p=[media isPlaying], l=[orientation isLocked];
    if (!updated || playing!=p) {
        [self setArt:p?@"MCPause":@"MCPlay" button:play];
        play.accessibilityLabel=p?@"Пауза":@"Воспроизвести";
    }
    if (!updated || locked!=l) {
        [self setArt:l?@"RotationLockButton":@"RotationUnlockButton" button:rotation];
        rotation.accessibilityValue=l?@"Включена":@"Выключена";
    }
    if (!brightness.tracking) brightness.value=[UIScreen mainScreen].brightness;
    updated=YES;playing=p;locked=l;
}
- (void)changed:(NSNotification *)notification {
    if ([NSThread isMainThread]) [self refresh];
    else dispatch_async(dispatch_get_main_queue(),^{if(self.window)[self refresh];});
}
- (void)pressed:(UIButton *)button {
    if (!self.window || !unlocked()) return;
    if (button==rotation) {
        if ([orientation isLocked]) [orientation unlock]; else [orientation lock];
    } else if (button==play) [media togglePlayPause];
    else if (button==previous || button==next) [media changeTrack:button==previous?-1:1];
    [self refresh];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,250*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if(self.window)[self refresh];
    });
}
- (void)dim:(UISlider *)sender {
    if(self.window && unlocked()) [backlight setBrightnessLevel:sender.value];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w=self.bounds.size.width, half=floor(w/2);
    rotation.frame=CGRectMake(w-round(w*.145)-37,3,74,76);
    previous.frame=CGRectMake(w-round(w*.845)-31,10,62,62);
    play.frame=CGRectMake(w-round(w*.625)-31,10,62,62);
    next.frame=CGRectMake(w-round(w*.405)-31,10,62,62);
    sun.center=CGPointMake(26,104);
    speaker.center=CGPointMake(half+22,104);
    brightness.frame=CGRectMake(47,82,half-62,44);
    volume.frame=CGRectMake(half+43,82,w-half-66,44);
}
- (void)drawRect:(CGRect)rect {
    CGFloat w=self.bounds.size.width, h=self.bounds.size.height;

    for(int i=0;i<2;i++){
        [[UIColor colorWithWhite:i alpha:i?.22:.65] setFill];
        UIRectFillUsingBlendMode(CGRectMake(w-round(w*.274)-2+i,13,1,56),kCGBlendModeNormal);
        UIRectFillUsingBlendMode(CGRectMake(0,h-2+i,w,1),kCGBlendModeNormal);
    }
}
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [super dealloc];
}
@end

static OSESwitcherControls *controls;
static BOOL hideControls;
// The top of the system linen bitmap includes a baked-in highlight.
// Use a single strip from its even middle for the clock pocket and controls.
@interface OSEControlLinen : UIView
@end
@implementation OSEControlLinen
- (void)drawRect:(CGRect)rect {
    [[UIColor colorWithRed:.21 green:.22 blue:.25 alpha:1] setFill];
    UIRectFill(self.bounds);
    UIImage *linen=switcherArt(@"BulletinListLinen");
    [linen drawInRect:CGRectMake(0,-600,480,1024)];
    [[UIColor colorWithWhite:0 alpha:.12] setFill];
    UIRectFillUsingBlendMode(self.bounds,kCGBlendModeNormal);
}
@end
static OSEControlLinen *linenStrip;
static UIView *drawerBar;
static BOOL barWasHidden;
static void arrangeControlLinen(UIView *view,UIView *panel) {
    if (!drawerBar) {
        Ivar ivar=class_getInstanceVariable([view class],"_statusBar");
        if (ivar && ivar_getTypeEncoding(ivar)[0]=='@') {
            UIView *bar=object_getIvar(view,ivar);
            if ([bar isKindOfClass:[UIView class]] && [bar isDescendantOfView:view]) {
                drawerBar=[bar retain];
                barWasHidden=bar.hidden;
            }
        }
    }
    if (drawerBar && !drawerBar.hidden) drawerBar.hidden=YES;
    CGRect frame=CGRectMake(0,0,panel.bounds.size.width,controls?CGRectGetMaxY(controls.frame):20);
    if (!linenStrip) {
        linenStrip=[[OSEControlLinen alloc] initWithFrame:frame];
        linenStrip.opaque=YES;
        linenStrip.userInteractionEnabled=NO;
        linenStrip.contentMode=UIViewContentModeRedraw;
        NSLog(@"OSESide linen height %.0f local bar %d",frame.size.height,!!drawerBar);
    }
    if (!CGRectEqualToRect(linenStrip.frame,frame)) linenStrip.frame=frame;
    if (linenStrip.superview!=panel) {
        if (controls.superview==panel) [panel insertSubview:linenStrip belowSubview:controls];
        else [panel addSubview:linenStrip];
    }
}
static void detachControls(void) {
    if (drawerBar) drawerBar.hidden=barWasHidden;
    [drawerBar release];drawerBar=nil;
    [linenStrip removeFromSuperview];[linenStrip release];linenStrip=nil;
    [controls removeFromSuperview];[controls release];controls=nil;
}
static BOOL inControls(UIView *view,CGPoint point) {
    return controls && controls.window && CGRectContainsPoint(controls.bounds,[controls convertPoint:point fromView:view]);
}
