#import <UIKit/UIKit.h>
#define SETTINGS @"/var/mobile/Library/Preferences/io.github.badrob0t." MODULE @".plist"
@interface NSObject (OSESpec)
-(id)propertyForKey:(NSString*)key;
@end
@interface PSListController:UIViewController
-(id)loadSpecifiersFromPlistName:(NSString*)name target:(id)target;
@end
@interface CONTROLLER:PSListController<UIAlertViewDelegate>
@end
@implementation CONTROLLER
-(id)specifiers{
    if(![self valueForKey:@"_specifiers"])
        [self setValue:[self loadSpecifiersFromPlistName:MODULE target:self] forKey:@"_specifiers"];
    return [self valueForKey:@"_specifiers"];
}
-(id)read:(id)s{
    NSDictionary *p=[NSDictionary dictionaryWithContentsOfFile:SETTINGS];
    return @([[p objectForKey:[s propertyForKey:@"key"]] boolValue]);
}
-(void)write:(id)value forSpecifier:(id)s{
    NSMutableDictionary *p=[NSMutableDictionary dictionaryWithContentsOfFile:SETTINGS] ?: [NSMutableDictionary dictionary];
    NSString *key=[s propertyForKey:@"key"];
    if(!key)return;
    [p setObject:@([value boolValue]) forKey:key];
    BOOL ok=[p writeToFile:SETTINGS atomically:YES];
    if(ok && [key isEqual:@"Enabled"])
        [[NSFileManager defaultManager] removeItemAtPath:SETTINGS @".starting" error:nil];
    if(!ok)[self alert:@"Не удалось сохранить настройки." confirm:NO];
}
-(void)alert:(NSString*)text confirm:(BOOL)confirm{
    UIAlertView *a=[[UIAlertView alloc] initWithTitle:MODULE message:text delegate:self cancelButtonTitle:@"Отмена" otherButtonTitles:nil];
    if(confirm)[a addButtonWithTitle:@"Перезапустить"];
    [a show];[a release];
}
-(void)preview:(id)s{
    if([[NSData data] writeToFile:SETTINGS @".preview" atomically:YES])
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),(CFStringRef)MODULE,NULL,NULL,YES);
}
-(void)restart:(id)s{[self alert:@"Сохраните изменения в открытых приложениях." confirm:YES];}
-(void)alertView:(UIAlertView*)v clickedButtonAtIndex:(NSInteger)i{
    if(i==1 && system("/usr/bin/killall -TERM SpringBoard")!=0)[self alert:@"Перезапустите интерфейс вручную." confirm:NO];
}
@end
