#import "../../prefs/Controller.m"
int main(void) { @autoreleasepool {
    OSEAppModesController *controller=[OSEAppModesController new];
    NSArray *rows=[controller specifiers];
    int settings=0, safari=0;
    for (PSSpecifier *s in rows) {
        NSString *key=[s propertyForKey:@"oseBundle"];
        if ([key isEqual:@"com.apple.Preferences"] || [key isEqual:@"com.apple.mobilesafari"]) {
            OSEWindowOptions *options=[OSEWindowOptions new];
            [options setSpecifier:s];
            NSArray *detail=[options specifiers];
            if (detail.count!=4) return 2;
            for(int i=1;i<=2;i++) {
                id option=[detail objectAtIndex:i];
                NSString *expected=i==1?OSEModeKey(key):OSEOrientationKey(key);
                if (![[option propertyForKey:@"oseOption"] isEqual:expected]) return 3;
                if ([[options option:option] unsignedIntValue]>2) return 4;
            }
            id bar=[detail objectAtIndex:3];
            if (![[bar propertyForKey:@"oseOption"] isEqual:OSEHideBarKey(key)]) return 5;
            if ([[options option:bar] boolValue]!=OSEHideBar(key)) return 6;
            printf("PASS: %s hideBar=%d\n",key.UTF8String,OSEHideBar(key));
        }
        settings|=[key isEqual:@"com.apple.Preferences"];
        safari|=[key isEqual:@"com.apple.mobilesafari"];
    }
    printf("rows=%lu settings=%d safari=%d\n",(unsigned long)rows.count,settings,safari);
    return !(settings && safari);
}}
