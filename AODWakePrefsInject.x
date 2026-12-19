// AODWakePrefsInject.x — v5.1
// 不依赖 PreferenceLoader：直接注入「设置」App（com.apple.Preferences），
// 在根列表 RootListController 的 specifiers 末尾追加一行，点进去就是我们自己的 PSListController 子类
// （AODWakePrefsController，位于 /Library/PreferenceBundles/AODWakePrefs.bundle）。
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>

#define AWPREFS_BUNDLE_PATH "/Library/PreferenceBundles/AODWakePrefs.bundle"
#define AWPREFS_EXEC_PATH   "/Library/PreferenceBundles/AODWakePrefs.bundle/AODWakePrefs"
#define AWPREFS_CLASS_NAME  "AODWakePrefsController"
#define AWPREFS_ROW_ID      "AODWAKE_ROW"

// 只声明用到的运行时方法，不依赖 Preferences 私有头
@interface PSSpecifier : NSObject
+ (id)preferenceSpecifierNamed:(NSString *)name
                        target:(id)target
                           set:(SEL)set
                           get:(SEL)get
                        detail:(Class)detail
                          cell:(int)cell
                          edit:(SEL)edit;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (id)propertyForKey:(NSString *)key;
@end

static Class AWPrefsControllerClass(void) {
    Class c = objc_getClass(AWPREFS_CLASS_NAME);
    if (c) return c;
    void *h = dlopen(AWPREFS_EXEC_PATH, RTLD_NOW | RTLD_GLOBAL);
    if (!h) {
        NSBundle *b = [NSBundle bundleWithPath:[NSString stringWithUTF8String:AWPREFS_BUNDLE_PATH]];
        if (b) [b load];
    }
    return objc_getClass(AWPREFS_CLASS_NAME);
}

static BOOL AWPrefsRowExists(NSArray *specs) {
    NSString *rowID = [NSString stringWithUTF8String:AWPREFS_ROW_ID];
    for (id s in specs) {
        if (![s respondsToSelector:@selector(propertyForKey:)]) continue;
        id v = [s propertyForKey:@"id"];
        if ([v isKindOfClass:[NSString class]] && [(NSString *)v isEqualToString:rowID]) return YES;
    }
    return NO;
}

%hook RootListController

- (id)specifiers {
    id orig = %orig;
    if (![orig isKindOfClass:[NSArray class]]) return orig;
    NSArray *specs = (NSArray *)orig;
    if (AWPrefsRowExists(specs)) return orig;

    Class ctrl = AWPrefsControllerClass();
    Class ps = objc_getClass("PSSpecifier");
    if (!ctrl || !ps) return orig;

    id row = [ps preferenceSpecifierNamed:@"AODWake 锁屏 · Dock · 状态栏"
                                   target:nil
                                      set:NULL
                                      get:NULL
                                   detail:ctrl
                                     cell:1          // PSLinkCell
                                     edit:NULL];
    if (!row) return orig;
    [row setProperty:[NSString stringWithUTF8String:AWPREFS_ROW_ID] forKey:@"id"];

    NSMutableArray *m = [specs mutableCopy];
    [m addObject:row];
    return m;
}

%end