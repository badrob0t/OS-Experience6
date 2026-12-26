#import "OSWindow.h"
#import "missioncontrol/OSThumbnailWrapper.h"
#import "OSViewController.h"
#import "missioncontrol/OSPaneThumbnail.h"
@implementation OSPane @end
@implementation OSPaneModel @end
@implementation OSDesktopPane @end
@implementation OSMCWindowLayoutManager @end
@implementation OSPaneThumbnail @end
@implementation OSSlider @end
@implementation OSThumbnailView
+(id)sharedInstance{return self;}
+(void)updatePressedThumbnails{}
+(id)wrapperView{return nil;}
+(CGPoint)center{return CGPointMake(384,128);}
@end
static BOOL active;
static UIView *host;
@implementation OSViewController
+(id)sharedInstance{return self;}
+(BOOL)missionControlIsActive{return active;}
+(id)slider{return host;}
@end
@interface OSWindow (Test)
-(void)handleMCPanGesture:(id)g;
@end
static NSInteger phase;
static int closes;
static CGFloat speed;
@interface OverviewWindow : OSWindow @end
@implementation OverviewWindow
-(void)stopButtonPressed { closes++; }
@end
@interface FakePan:NSObject @end
@implementation FakePan
-(CGPoint)translationInView:(id)v{return CGPointMake(4,-80);}
-(CGPoint)velocityInView:(id)v{return CGPointMake(0,speed);}
-(NSInteger)state{return phase;}
-(CGPoint)locationInView:(id)v{return CGPointMake(12,phase==1?20:10);}
@end
int main(){@autoreleasepool{
[UIView setAnimationsEnabled:NO];
OSThumbnailWrapper *row=[OSThumbnailWrapper new];
UIView *first=[[UIView alloc] initWithFrame:CGRectMake(0,0,115,154)];
UIView *second=[[UIView alloc] initWithFrame:CGRectMake(135,0,115,154)];
[row addSubview:first]; [row addSubview:second];
[row forceLayoutSubviews];
CGRect fixed=row.frame;
for(int i=0;i<=320;i+=8){
    first.transform=CGAffineTransformMakeTranslation(0,-i);
    [row forceLayoutSubviews];
    if(!CGRectEqualToRect(row.frame,fixed))return 3;
}
puts("PASS: thumbnail row remains fixed");
host=[[UIView alloc]initWithFrame:CGRectMake(0,0,768,1024)];
OSWindow *w=[[OverviewWindow alloc]initWithFrame:CGRectMake(0,0,400,300)];
w.maxScale=50;
[host addSubview:w];
id g=[FakePan new];
for(int i=0;i<2;i++){
 active=i;
 if(active)w.transform=CGAffineTransformMakeScale(.5,.5);
 for(phase=1;phase<=2;phase++) [w handleMCPanGesture:g];
 if(active && w.transform.a!=.5) return 4;
 printf("%s drag scale %.3f\n",active?"overview":"desktop",w.transform.a);
 phase=4;[w handleMCPanGesture:g];printf("cancel %.3f\n",w.transform.a);
}
for (int i=0;i<2;i++) {
    active=i;
    speed=-700;
    for (phase=1;phase<=3;phase++) [w handleMCPanGesture:g];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.30]];
    if (closes!=i) return 1;
}
if(CGRectGetMaxY(w.frame)>=0 || w.transform.a!=.5) return 5;
puts("PASS: window moved above screen at unchanged scale");
speed=-80;
for (phase=1;phase<=3;phase++) [w handleMCPanGesture:g];
if (closes!=1) return 2;
puts("PASS: only fast upward overview swipes close a window");
}}
