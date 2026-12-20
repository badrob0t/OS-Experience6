#import <UIKit/UIKit.h>
#import "launchpad/UIImage+StackBlur.h"
#include <mach/mach_time.h>
#include <dlfcn.h>
#include <unistd.h>
static volatile int done=0;
static uint64_t peak=0;
static int (*info)(int,int,uint64_t,void*,int);
static uint64_t readRSS(void){uint64_t t[12]={0};info(getpid(),4,0,t,sizeof t);return t[1];}
int main(){@autoreleasepool{
 info=dlsym(RTLD_DEFAULT,"proc_pidinfo");
 mach_timebase_info_data_t scale;mach_timebase_info(&scale);
 uint64_t t[12]={0};info(getpid(),4,0,t,sizeof t);uint64_t start=mach_absolute_time(),cpu=t[2]+t[3];
 while(mach_absolute_time()-start<2400000){}
 info(getpid(),4,0,t,sizeof t);printf("CPU time units per tick %.3f\n",(t[2]+t[3]-cpu)*1./(mach_absolute_time()-start));
 UIGraphicsBeginImageContextWithOptions(CGSizeMake(1536,2048),YES,1);
 [[UIColor redColor] setFill]; UIRectFill(CGRectMake(0,0,1536,2048));
 [[UIColor blueColor] setFill]; UIRectFill(CGRectMake(768,0,768,2048));
 UIImage *image=UIGraphicsGetImageFromCurrentImageContext();UIGraphicsEndImageContext();
 uint64_t base=readRSS();
 dispatch_group_t group=dispatch_group_create();
 dispatch_group_async(group,dispatch_get_global_queue(0,0),^{while(!done){uint64_t v=readRSS();if(v>peak)peak=v;usleep(2000);}});
 start=mach_absolute_time(); UIImage *out=[image stackBlur:50];
 double ms=(mach_absolute_time()-start)*1e-6*scale.numer/scale.denom;
 done=1;dispatch_group_wait(group,DISPATCH_TIME_FOREVER);
 printf("ms=%.2f extraMiB=%.2f bitmap=%zu x %zu size=%.1f x %.1f\n",ms,(peak-base)/1048576.,CGImageGetWidth(out.CGImage),CGImageGetHeight(out.CGImage),out.size.width,out.size.height);
 return out==nil;
}}
