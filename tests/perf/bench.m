#import "missioncontrol/OSPaneThumbnail.h"
#import "OSDesktopPane.h"
#import "missioncontrol/OSThumbnailPlaceholder.h"
#import <mach/mach_time.h>
#include <dlfcn.h>
#include <unistd.h>
#include <sys/resource.h>
static int freed=0;
@implementation OSDesktopPane
-(void)dealloc {freed++;[super dealloc];}
@end
@implementation OSPane
@end
@implementation OSAppPane
@end
@implementation OSThumbnailView
+(id)sharedInstance {return nil;}
@end
@implementation OSPaneModel
+(id)sharedInstance {return nil;}
@end
static unsigned long long rss(void){
 int (*info)(int,int,uint64_t,void*,int)=dlsym(RTLD_DEFAULT,"proc_pidinfo");
 uint64_t t[12]={0}; if(info)info(getpid(),4,0,t,sizeof(t));return t[1];
}
static void drain(void){
 __block BOOL done=NO;
 dispatch_async(dispatch_get_main_queue(),^{dispatch_async(dispatch_get_main_queue(),^{done=YES;});});
 while(!done) CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.005,true);
}
int main(){@autoreleasepool{
 setbuf(stdout,NULL);
 [UIView setAnimationsEnabled:NO];
 printf("scale %.1f\n", [UIScreen mainScreen].scale);
 UIView *host=[[[UIView alloc] initWithFrame:CGRectMake(0,0,768,1024)] autorelease];
 for(int pass=0;pass<4;pass++){
   uint64_t a=mach_absolute_time(); int count=pass?20:2;
   for(int j=0;j<count;j++){@autoreleasepool{
     OSDesktopPane *p=[[OSDesktopPane alloc] initWithFrame:host.bounds];
     p.backgroundColor=[UIColor blueColor];
     OSPaneThumbnail *t=[[OSPaneThumbnail alloc] initWithFrame:CGRectMake(0,0,115.2,153.6)];
     t.pane=p;
     t.placeholder=[[[OSThumbnailPlaceholder alloc] initWithPane:p] autorelease];
     t.imageView=[[[UIImageView alloc] initWithFrame:t.bounds] autorelease];
     [host addSubview:t]; [p release];
     t.bounds=CGRectMake(0,0,115.2,153.6);
     [t updateImageAnimated:NO];drain();
     if(j==0) printf("bitmap %lu x %lu\n",(unsigned long)CGImageGetWidth(t.imageView.image.CGImage),(unsigned long)CGImageGetHeight(t.imageView.image.CGImage));
     [t removeFromSuperview]; [t release];drain();
   }}
   mach_timebase_info_data_t scale;mach_timebase_info(&scale);
   printf("cycles=%d freed=%d rss=%llu totalMs=%.2f\n",count,freed,rss(),(mach_absolute_time()-a)*1e-6*scale.numer/scale.denom);
 }
}return 0;}
