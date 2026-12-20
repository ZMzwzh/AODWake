// AWPrefs.h — 共享工具：偏好读写 / 颜色字体 / 日期格式 / 电池 / 路径
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <math.h>

#define AW_DOMAIN @"com.qwenwork.aodwake"
#define AW_LEGACY_DOMAIN @"com.qwenwork.wallx"

BOOL AWLogEnabled(void);
#define AWLog(fmt, ...) do { if (AWLogEnabled()) { NSLog((@"[AODWake] " fmt), ##__VA_ARGS__); } } while (0)

BOOL AWPrefBool(NSString *key, BOOL fallback);
void AWPrefSetBool(NSString *key, BOOL value);
CGFloat AWPrefFloat(NSString *key, CGFloat fallback);
void AWPrefSetFloat(NSString *key, CGFloat value);
NSInteger AWPrefInt(NSString *key, NSInteger fallback);
/// 宽松读取整数：同时兼容 number 与 string 类型（PSLinkListCell 可能写成字符串）
NSInteger AWPrefInteger(NSString *key, NSInteger fallback);
void AWPrefSetInt(NSString *key, NSInteger value);
NSString *AWPrefString(NSString *key, NSString *fallback);
void AWPrefSetString(NSString *key, NSString *value);
id AWLegacyWallXPref(NSString *key);

BOOL AWParseHex(NSString *hex, CGFloat *r, CGFloat *g, CGFloat *b);
UIColor *AWColorFromHex(NSString *hex, CGFloat alpha);
UIFont *AWFontNamed(NSString *name, CGFloat size);

NSString *AWTimeFormatString(void);
NSString *AWLunarDateText(NSDate *date);      // 例：丙午年二月十四
NSString *AWLongDateText(NSDate *date);       // 中文：4月1日周三 · 丙午年二月十四
NSString *AWShortDateText(NSDate *date);      // 例：12月19日 周六
NSString *AWDateTextForStyle(NSInteger style, NSDate *date);

NSString *AWAppSupportDir(void);
NSString *AWEnsureDirectory(NSString *path);

void AWEnsureBatteryMonitoring(void);
BOOL AWIsCharging(void);
float AWBatteryLevel(void);

/// 以 killall -9 结束指定进程（失败静默，例如无权限结束 root 守护进程）
void AWKillProcess(const char *name);
/// 一键修复 App Store：清理 App Store / appstored 等缓存并重启相关服务
void AWRepairAppStore(void);

/// 安全启动守护（v5.2）：连续异常启动后自动降级到 5.0 稳定行为，避免反复进安全模式
BOOL AWSafeBootActive(void);
void AWClearSafeBoot(void);
void AWBootGuardBegin(void);
/// 诊断日志：追加到 /var/mobile/Library/AODWake/diag.log
void AWDiagLog(NSString *fmt, ...);
