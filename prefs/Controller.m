#import <UIKit/UIKit.h>
#import "../OSESettings.h"
// Runtime uses the iOS 6 Preferences framework. Do not assume its ivar layout.
@interface PSListController : UIViewController
- (NSArray *)loadSpecifiersFromPlistName:(NSString *)name target:(id)target;
@end
@interface OSExperienceListController : PSListController <UIAlertViewDelegate>
@end
@implementation OSExperienceListController
- (id)specifiers {
    if (![self valueForKey:@"_specifiers"]) {
        NSArray *list=[self loadSpecifiersFromPlistName:@"OSExperience" target:self];
        [self setValue:list forKey:@"_specifiers"];
    }
    return [self valueForKey:@"_specifiers"];
}
- (void)notice:(NSString *)message confirm:(BOOL)confirm {
    UIAlertView *a=[[UIAlertView alloc] initWithTitle:@"OS Experience6" message:message delegate:self cancelButtonTitle:@"Закрыть" otherButtonTitles:nil];
    if(confirm) [a addButtonWithTitle:@"Перезапустить"];
    [a show]; [a release];
}
- (BOOL)save:(NSNumber *)v key:(NSString *)key {
    NSMutableDictionary *d=[NSMutableDictionary dictionaryWithContentsOfFile:OSEPath];
    if(!d) d=[NSMutableDictionary dictionary];
    [d setObject:v forKey:key];
    if([d writeToFile:OSEPath atomically:YES]) return YES;
    [self notice:@"Не удалось сохранить настройки." confirm:NO]; return NO;
}
- (id)getEnabled:(id)s {return @(OSEValue(@"ENABLED",1,0,1)!=0);}
- (void)setEnabled:(NSNumber *)v forSpecifier:(id)s {
    if([self save:v key:@"ENABLED"]) [self restart:s];
}
- (id)getWindowedLaunch:(id)s {return @(OSEValue(@"WINDOWED_LAUNCH",1,0,1)!=0);}
- (void)setWindowedLaunch:(NSNumber *)v forSpecifier:(id)s {[self save:v key:@"WINDOWED_LAUNCH"];}
- (id)getLivePreviews:(id)s {return @(OSEValue(@"LIVE_PREVIEWS",0,0,1)!=0);}
- (void)setLivePreviews:(NSNumber *)v forSpecifier:(id)s {[self save:v key:@"LIVE_PREVIEWS"];}
- (id)getAppTransitionSpeed:(id)s {return @(OSESpeed());}
- (void)setAppTransitionSpeed:(NSNumber *)v forSpecifier:(id)s {[self save:v key:@"SCROLL_TO_PANE_DURATION"];}
- (id)getAutoDock:(id)s {return @(OSEValue(@"AUTO_HIDE_DOCK",1,0,1)!=0);}
- (void)setAutoDock:(NSNumber *)v forSpecifier:(id)s {
    if([self save:v key:@"AUTO_HIDE_DOCK"])
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),CFSTR("com.eswick.osexperience.dock"),NULL,NULL,YES);
}
- (id)getSnap:(id)s {return @(OSEValue(@"SNAP",1,0,1)!=0);}
- (void)setSnap:(NSNumber *)v forSpecifier:(id)s {[self save:v key:@"SNAP"];}
- (id)getMargin:(id)s {return @(OSEValue(@"SNAP_MARGIN",20,5,60));}
- (void)setMargin:(NSNumber *)v forSpecifier:(id)s {[self save:v key:@"SNAP_MARGIN"];}
- (void)restart:(id)s {
    [self notice:@"Для включения и отключения твика нужен перезапуск интерфейса. Сохраните изменения в открытых приложениях." confirm:YES];
}
- (void)alertView:(UIAlertView *)a clickedButtonAtIndex:(NSInteger)i {
    if(i==1 && system("/usr/bin/killall -9 backboardd")!=0)
        [self notice:@"Перезапустите интерфейс вручную." confirm:NO];
}
@end
