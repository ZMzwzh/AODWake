// AODWakePrefs.m — 设置 App 内的 AODWake 入口（PreferenceBundle）
// 提供：一键打开锁屏壁纸图库（跨进程 Darwin 通知）、注销 SpringBoard，以及全部功能开关。
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <dispatch/dispatch.h>
#import <spawn.h>
#import <sys/wait.h>

@interface PSListController : UIViewController
- (id)specifiers;
- (id)loadSpecifiersFromPlistName:(NSString *)name target:(id)target;
- (void)reloadSpecifiers;
@end

@interface AODWakePrefsController : PSListController
@end

@implementation AODWakePrefsController {
    NSArray *_specs;
}

/// 由 AODWakePrefsInject 在「设置」进程里 dlopen 本 bundle 后使用：显式指定 bundle 路径，
/// 保证 loadSpecifiersFromPlistName:@"Root" 一定能找到本 bundle 里的 Root.plist。
+ (NSBundle *)bundle {
    NSBundle *b = [NSBundle bundleWithPath:@"/Library/PreferenceBundles/AODWakePrefs.bundle"];
    return b ?: [NSBundle bundleForClass:self];
}

- (NSBundle *)bundle {
    NSBundle *b = [NSBundle bundleWithPath:@"/Library/PreferenceBundles/AODWakePrefs.bundle"];
    return b ?: [NSBundle bundleForClass:[self class]];
}

- (id)specifiers {
    if (!_specs) {
        _specs = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specs;
}

- (void)aw_killProcess:(const char *)name {
    pid_t pid = 0;
    char *const args[] = { (char *)"killall", (char *)"-9", (char *)name, NULL };
    posix_spawn(&pid, "/usr/bin/killall", NULL, NULL, args, NULL);
}

/// 「打开壁纸图库」：通知 SpringBoard 里的插件弹出图库，然后退出设置 App 让图库显示在最上层
- (void)aw_openGallery {
    // 用 CoreFoundation 的 Darwin 通知（等价 notify_post，且不依赖 libnotify 是否已加载）
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         CFSTR("com.qwenwork.aodwake.opengallery"),
                                         NULL, NULL, true);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self aw_killProcess:"Preferences"];
    });
}

/// 「一键修复 App Store」：清理 App Store / appstored 等缓存并重启相关服务（不清理账号偏好）
- (void)aw_repairStore {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *caches = @[
        @"/var/mobile/Library/Caches/com.apple.AppStore",
        @"/var/mobile/Library/Caches/com.apple.appstoreagent",
        @"/var/mobile/Library/Caches/com.apple.appstored",
        @"/var/mobile/Library/Caches/com.apple.itunesstored",
        @"/var/mobile/Library/Caches/com.apple.storebookkeeper",
        @"/var/mobile/Library/Caches/com.apple.storeassetd",
        @"/var/mobile/Library/Caches/com.apple.storekitagent",
    ];
    for (NSString *p in caches) {
        if ([fm fileExistsAtPath:p]) {
            [fm removeItemAtPath:p error:NULL];
        }
    }
    NSArray *procs = @[ @"AppStore", @"appstored", @"itunesstored", @"storeassetd", @"appstoreagent" ];
    for (NSString *name in procs) {
        [self aw_killProcess:[name UTF8String]];
    }
}

/// 「登录修复模式」：关闭版本伪装 + 修复 App Store，避免登录流程因伪装而卡住
- (void)aw_loginFix {
    CFPreferencesSetAppValue(CFSTR("StoreSpoofEnabled"), kCFBooleanFalse, CFSTR("com.qwenwork.aodwake"));
    CFPreferencesAppSynchronize(CFSTR("com.qwenwork.aodwake"));
    [self aw_repairStore];
}

/// 「注销 SpringBoard」
- (void)aw_respring {
    [self aw_killProcess:"SpringBoard"];
}

@end
