#import "../../prefs/Controller.m"
int main(void) { @autoreleasepool {
    NSString *a=@"com.apple.Preferences", *b=@"com.apple.mobilesafari";
    if (!OSELaunchWindowed(nil,a)) return 7;
    for (int global=0;global<=1;global++) for (int mode=0;mode<=2;mode++) {
        NSDictionary *prefs=@{@"WINDOWED_LAUNCH":@(global),OSELaunchKey(a):@(mode)};
        if (OSELaunchWindowed(prefs,a)!=(mode?mode==1:global)) return 8;
        if (OSELaunchWindowed(prefs,b)!=global) return 9;
    }
    puts("PASS: launch defaults, six combinations and app isolation");
    OSEAppModesController *controller=[OSEAppModesController new];
    NSArray *rows=[controller specifiers];
    int settings=0, safari=0;
    for (PSSpecifier *s in rows) {
        NSString *key=[s propertyForKey:@"oseBundle"];
        if (key.length) {
            OSEWindowOptions *options=[OSEWindowOptions new];
            [options setSpecifier:s];
            NSArray *detail=[options specifiers];
            if (detail.count<2 || ![[[detail objectAtIndex:1] propertyForKey:@"oseOption"] isEqual:OSELaunchKey(key)]) return 10;
            if ([key isEqual:@"com.saurik.Cydia"]) {
                if (detail.count!=2) return 11;
                puts("PASS: Cydia launch only");
                continue;
            }
            if (detail.count!=5) return 2;
            for(int i=1;i<=2;i++) {
                id option=[detail objectAtIndex:i+1];
                NSString *expected=i==1?OSEModeKey(key):OSEOrientationKey(key);
                if (![[option propertyForKey:@"oseOption"] isEqual:expected]) return 3;
                if ([[options option:option] unsignedIntValue]>2) return 4;
            }
            id bar=[detail objectAtIndex:4];
            if (![[bar propertyForKey:@"oseOption"] isEqual:OSEHideBarKey(key)]) return 5;
            if ([[options option:bar] boolValue]!=OSEHideBar(key)) return 6;
            if ([key isEqual:a] || [key isEqual:b]) printf("PASS: %s hideBar=%d\n",key.UTF8String,OSEHideBar(key));
        }
        settings|=[key isEqual:@"com.apple.Preferences"];
        safari|=[key isEqual:@"com.apple.mobilesafari"];
    }
    printf("rows=%lu settings=%d safari=%d\n",(unsigned long)rows.count,settings,safari);
    return !(settings && safari);
}}
