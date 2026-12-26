#import "../../prefs/Controller.m"
int main(void) { @autoreleasepool {
    OSEAppModesController *controller=[OSEAppModesController new];
    NSArray *rows=[controller specifiers];
    int settings=0, safari=0;
    for (PSSpecifier *s in rows) {
        NSString *key=[s propertyForKey:@"oseBundle"];
        settings|=[key isEqual:@"com.apple.Preferences"];
        safari|=[key isEqual:@"com.apple.mobilesafari"];
    }
    printf("rows=%lu settings=%d safari=%d\n",(unsigned long)rows.count,settings,safari);
    return !(settings && safari);
}}
