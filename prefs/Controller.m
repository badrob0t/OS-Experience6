#import <UIKit/UIKit.h>
#import "../OSESettings.h"
// Runtime uses the iOS 6 Preferences framework. Do not assume its ivar layout.
@interface PSListController : UIViewController
- (id)specifier;
- (void)setSpecifier:(id)sender;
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

extern CFArrayRef SBSCopyApplicationDisplayIdentifiers(BOOL activeOnly, BOOL debug);
extern CFStringRef SBSCopyLocalizedApplicationNameForDisplayIdentifier(CFStringRef identifier);
@interface PSSpecifier : NSObject
+ (id)preferenceSpecifierNamed:(NSString *)title target:(id)target set:(SEL)set get:(SEL)get detail:(Class)detail cell:(NSInteger)cell edit:(Class)edit;
+ (id)emptyGroupSpecifier;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (id)propertyForKey:(NSString *)key;
- (void)setValues:(NSArray *)values titles:(NSArray *)titles;
@end

@interface OSEWindowOptions : OSExperienceListController
@end
@implementation OSEWindowOptions
- (id)specifiers {
    NSArray *cached=[self valueForKey:@"_specifiers"];
    if (cached) return cached;
    NSString *key=[[self specifier] propertyForKey:@"oseBundle"];
    if (!key.length) return @[];
    PSSpecifier *group=[PSSpecifier emptyGroupSpecifier];
    [group setProperty:@"Режим открытия применяется при следующем запуске. Уже открытое приложение останется в текущем режиме." forKey:@"footerText"];
    NSMutableArray *rows=[NSMutableArray arrayWithObject:group];
    PSSpecifier *launch=[PSSpecifier preferenceSpecifierNamed:@"Открывать" target:self set:@selector(setOption:forSpecifier:) get:@selector(option:) detail:NSClassFromString(@"PSListItemsController") cell:2 edit:Nil];
    [launch setProperty:OSELaunchKey(key) forKey:@"oseOption"];
    [launch setValues:@[@0,@1,@2] titles:@[@"По общей настройке",@"В окне",@"На весь экран"]];
    [rows addObject:launch];
    // Only SpringBoard handles launch mode. Cydia has no in-app hooks.
    if ([key isEqual:@"com.saurik.Cydia"]) {
        [self setValue:rows forKey:@"_specifiers"];
        return rows;
    }
    for (int i=0;i<2;i++) {
        PSSpecifier *row=[PSSpecifier preferenceSpecifierNamed:i?@"Ориентация окна":@"Режим отображения" target:self set:@selector(setOption:forSpecifier:) get:@selector(option:) detail:NSClassFromString(@"PSListItemsController") cell:2 edit:Nil];
        [row setProperty:i?OSEOrientationKey(key):OSEModeKey(key) forKey:@"oseOption"];
        [row setValues:@[@0,@1,@2] titles:i?@[@"Портретная",@"Альбомная",@"Как в приложении"]:@[@"Масштаб",@"Адаптивный",@"Авто"]];
        [rows addObject:row];
    }
    PSSpecifier *bar=[PSSpecifier preferenceSpecifierNamed:@"Скрывать строку состояния" target:self set:@selector(setOption:forSpecifier:) get:@selector(option:) detail:Nil cell:6 edit:Nil];
    [bar setProperty:OSEHideBarKey(key) forKey:@"oseOption"];
    [bar setProperty:key forKey:@"oseBarBundle"];
    [rows addObject:bar];
    [self setValue:rows forKey:@"_specifiers"];
    return rows;
}
- (id)option:(PSSpecifier *)s {
    NSString *bundle=[s propertyForKey:@"oseBarBundle"];
    if (bundle) return @(OSEHideBar(bundle));
    return @((int)OSEValue([s propertyForKey:@"oseOption"],0,0,2));
}
- (void)setOption:(NSNumber *)value forSpecifier:(PSSpecifier *)s {
    NSString *key=[s propertyForKey:@"oseOption"];
    if (!key || ![@[@0,@1,@2] containsObject:value] || ![self save:value key:key]) return;
    if (![key hasPrefix:@"LaunchMode."])
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),CFSTR(OSEModeChanged),NULL,NULL,YES);
}
@end

@interface OSEAppModesController : OSExperienceListController
@end
@implementation OSEAppModesController
- (id)specifiers {
    NSArray *cached=[self valueForKey:@"_specifiers"];
    if (cached) return cached;
    NSMutableArray *rows=[NSMutableArray array];
    PSSpecifier *group=[PSSpecifier emptyGroupSpecifier];
    [group setProperty:@"Масштаб уменьшает всё окно. Адаптивный режим сохраняет масштаб 50% и меняет разметку при перетаскивании стрелок. Авто использует масштаб в узких окнах. Если кнопки обрезаны, верните масштаб." forKey:@"footerText"];
    [rows addObject:group];
    NSArray *ids=[(NSArray *)SBSCopyApplicationDisplayIdentifiers(NO,NO) autorelease];
    NSMutableDictionary *names=[NSMutableDictionary dictionary];
    for (NSString *key in ids) {
        if (![key isKindOfClass:[NSString class]] || !key.length || [key isEqual:@"com.apple.springboard"]) continue;
        NSString *name=[(NSString *)SBSCopyLocalizedApplicationNameForDisplayIdentifier((CFStringRef)key) autorelease];
        if (name.length) [names setObject:name forKey:key];
    }
    for (NSString *key in [names keysSortedByValueUsingSelector:@selector(localizedCaseInsensitiveCompare:)]) {
        PSSpecifier *row=[PSSpecifier preferenceSpecifierNamed:[names objectForKey:key] target:self set:NULL get:NULL detail:[OSEWindowOptions class] cell:1 edit:Nil];
        [row setProperty:key forKey:@"oseBundle"];
        [row setProperty:@YES forKey:@"isController"];
        [rows addObject:row];
    }
    [self setValue:rows forKey:@"_specifiers"];
    return rows;
}
@end
