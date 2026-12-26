#import "OSWindow.h"
#import "OSViewController.h"
#import "missioncontrol/OSPaneThumbnail.h"
@implementation OSPane @end
@implementation OSPaneModel @end
@implementation OSDesktopPane @end
@implementation OSMCWindowLayoutManager @end
@implementation OSPaneThumbnail @end
@implementation OSSlider @end
@implementation OSThumbnailView
+(id)sharedInstance{return nil;}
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
host=[[UIView alloc]initWithFrame:CGRectMake(0,0,768,1024)];
OSWindow *w=[[OverviewWindow alloc]initWithFrame:CGRectMake(0,0,400,300)];
w.maxScale=50;
[host addSubview:w];
id g=[FakePan new];
for(int i=0;i<2;i++){
 active=i;
 if(active)w.transform=CGAffineTransformMakeScale(.5,.5);
 for(phase=1;phase<=2;phase++) [w handleMCPanGesture:g];
 printf("%s drag scale %.3f\n",active?"overview":"desktop",w.transform.a);
 phase=4;[w handleMCPanGesture:g];printf("cancel %.3f\n",w.transform.a);
}
for (int i=0;i<2;i++) {
    active=i;
    speed=-700;
    for (phase=1;phase<=3;phase++) [w handleMCPanGesture:g];
    if (closes!=i) return 1;
}
speed=-80;
for (phase=1;phase<=3;phase++) [w handleMCPanGesture:g];
if (closes!=1) return 2;
puts("PASS: only fast upward overview swipes close a window");
}}
