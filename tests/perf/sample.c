#include <stdio.h>
#include <stdint.h>
#include <unistd.h>
#include <stdlib.h>
#include <dlfcn.h>
#include <mach/mach_time.h>
#include <errno.h>
typedef struct {uint64_t virtual_size,rss,user,sys,tu,ts; int32_t counters[12];} Info;
int main(int argc,char**argv) {
 if(argc<3) return 1;
 int (*info)(int,int,uint64_t,void*,int)=dlsym(RTLD_DEFAULT,"proc_pidinfo");
 if(!info){puts("proc_pidinfo unavailable");return 1;}
 mach_timebase_info_data_t scale;mach_timebase_info(&scale);
 printf("scale %u/%u\n",scale.numer,scale.denom);
 for(int i=0;i<=atoi(argv[1]);i++){
 for(int j=2;j<argc;j++){
 Info t={0}; int n=info(atoi(argv[j]),4,0,&t,sizeof(t));
 if(n!=sizeof(t)){printf("read %d errno %d\n",n,errno);return 2;}
 printf("%s %llu %llu %llu %d\n",argv[j],mach_absolute_time(),t.rss,t.user+t.sys,t.counters[9]);
 }fflush(stdout);if(i<atoi(argv[1]))sleep(1);}
}
