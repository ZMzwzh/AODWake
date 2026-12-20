#import "AWPrefs.h"
#import <spawn.h>
#import <stdarg.h>

#pragma mark - 日志与偏好

BOOL AWLogEnabled(void) {
    return AWPrefBool(@"DebugLog", NO);
}

BOOL AWPrefBool(NSString *key, BOOL fallback) {
    if (key.length == 0) return fallback;
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
    Boolean exists = false;
    Boolean value = CFPreferencesGetAppBooleanValue((__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN, &exists);
    return exists ? (value ? YES : NO) : fallback;
}

void AWPrefSetBool(NSString *key, BOOL value) {
    if (key.length == 0) return;
    CFPreferencesSetAppValue((CFPropertyListRef)(value ? kCFBooleanTrue : kCFBooleanFalse),
                             (__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN);
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
}

CGFloat AWPrefFloat(NSString *key, CGFloat fallback) {
    if (key.length == 0) return fallback;
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
    CFPropertyListRef raw = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN);
    if (raw == NULL) return fallback;
    CGFloat result = fallback;
    if (CFGetTypeID(raw) == CFNumberGetTypeID() || CFGetTypeID(raw) == CFBooleanGetTypeID()) {
        result = (CGFloat)[(__bridge NSNumber *)raw doubleValue];
    }
    CFRelease(raw);
    return result;
}

void AWPrefSetFloat(NSString *key, CGFloat value) {
    if (key.length == 0) return;
    NSNumber *n = [NSNumber numberWithDouble:(double)value];
    CFPreferencesSetAppValue((__bridge CFPropertyListRef)n, (__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN);
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
}

NSInteger AWPrefInt(NSString *key, NSInteger fallback) {
    if (key.length == 0) return fallback;
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
    Boolean exists = false;
    CFIndex value = CFPreferencesGetAppIntegerValue((__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN, &exists);
    return exists ? (NSInteger)value : fallback;
}

void AWPrefSetInt(NSString *key, NSInteger value) {
    if (key.length == 0) return;
    NSNumber *n = [NSNumber numberWithInteger:value];
    CFPreferencesSetAppValue((__bridge CFPropertyListRef)n, (__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN);
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
}

NSInteger AWPrefInteger(NSString *key, NSInteger fallback) {
    if (key.length == 0) return fallback;
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
    CFPropertyListRef raw = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN);
    if (raw == NULL) return fallback;
    NSInteger result = fallback;
    CFTypeID tid = CFGetTypeID(raw);
    if (tid == CFNumberGetTypeID() || tid == CFBooleanGetTypeID()) {
        result = [(__bridge NSNumber *)raw integerValue];
    } else if (tid == CFStringGetTypeID()) {
        result = [(__bridge NSString *)raw integerValue];
    }
    CFRelease(raw);
    return result;
}

NSString *AWPrefString(NSString *key, NSString *fallback) {
    if (key.length == 0) return fallback;
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
    CFPropertyListRef raw = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN);
    NSString *result = nil;
    if (raw != NULL) {
        if (CFGetTypeID(raw) == CFStringGetTypeID()) result = [(__bridge NSString *)raw copy];
        CFRelease(raw);
    }
    return (result.length > 0) ? result : fallback;
}

void AWPrefSetString(NSString *key, NSString *value) {
    if (key.length == 0) return;
    NSString *v = value ?: @"";
    CFPreferencesSetAppValue((__bridge CFPropertyListRef)v, (__bridge CFStringRef)key, (__bridge CFStringRef)AW_DOMAIN);
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_DOMAIN);
}

id AWLegacyWallXPref(NSString *key) {
    if (key.length == 0) return nil;
    CFPreferencesAppSynchronize((__bridge CFStringRef)AW_LEGACY_DOMAIN);
    CFPropertyListRef raw = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)AW_LEGACY_DOMAIN);
    if (raw == NULL) return nil;
    return (__bridge_transfer id)raw;
}

#pragma mark - 颜色 / 字体

static int aw_hexval(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

BOOL AWParseHex(NSString *hex, CGFloat *r, CGFloat *g, CGFloat *b) {
    if (![hex isKindOfClass:[NSString class]] || hex.length == 0) return NO;
    const char *s = [hex UTF8String];
    if (!s) return NO;
    if (s[0] == '#') s++;
    for (int i = 0; i < 6; i++) {
        if (s[i] == '\0' || aw_hexval(s[i]) < 0) return NO;
    }
    int rv = aw_hexval(s[0]) * 16 + aw_hexval(s[1]);
    int gv = aw_hexval(s[2]) * 16 + aw_hexval(s[3]);
    int bv = aw_hexval(s[4]) * 16 + aw_hexval(s[5]);
    if (r) *r = rv / 255.0;
    if (g) *g = gv / 255.0;
    if (b) *b = bv / 255.0;
    return YES;
}

UIColor *AWColorFromHex(NSString *hex, CGFloat alpha) {
    CGFloat r = 1.0, g = 1.0, b = 1.0;
    if (!AWParseHex(hex, &r, &g, &b)) { r = 1.0; g = 1.0; b = 1.0; }
    if (alpha < 0.0) alpha = 0.0;
    if (alpha > 1.0) alpha = 1.0;
    return [UIColor colorWithRed:r green:g blue:b alpha:alpha];
}

UIFont *AWFontNamed(NSString *name, CGFloat size) {
    UIFont *f = nil;
    if ([name isKindOfClass:[NSString class]] && name.length > 0 && ![name isEqualToString:@"system"]) {
        if ([name isEqualToString:@"system-rounded"]) {
            // iOS 12 没有 SF Rounded 的系统 API，用圆润的 Arial Rounded MT Bold 近似 iOS 16/27 的圆润粗体
            f = [UIFont fontWithName:@"ArialRoundedMTBold" size:size];
            if (!f) f = [UIFont fontWithName:@"AvenirNextRoundedPro-Bold" size:size];
            if (!f) f = [UIFont systemFontOfSize:size weight:UIFontWeightHeavy];
        } else if ([name isEqualToString:@"system-heavy"]) {
            f = [UIFont systemFontOfSize:size weight:UIFontWeightHeavy];
        } else if ([name isEqualToString:@"system-black"]) {
            f = [UIFont systemFontOfSize:size weight:UIFontWeightBlack];
        } else if ([name isEqualToString:@"system-bold"]) {
            f = [UIFont systemFontOfSize:size weight:UIFontWeightBold];
        } else if ([name isEqualToString:@"system-semibold"]) {
            f = [UIFont systemFontOfSize:size weight:UIFontWeightSemibold];
        } else {
            f = [UIFont fontWithName:name size:size];
        }
    }
    if (!f) f = [UIFont systemFontOfSize:size weight:UIFontWeightHeavy];
    return f;
}

#pragma mark - 日期格式

static BOOL aw_isChineseLocale(void) {
    static BOOL zh = NO;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *lang = [[NSLocale preferredLanguages].firstObject ?: @"" lowercaseString];
        zh = [lang hasPrefix:@"zh"];
    });
    return zh;
}

NSString *AWTimeFormatString(void) {
    static NSString *fmt = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSLocale *loc = [NSLocale currentLocale];
        NSString *tpl = [NSDateFormatter dateFormatFromTemplate:@"j" options:0 locale:loc] ?: @"";
        BOOL uses24 = ([tpl rangeOfString:@"H"].location != NSNotFound) || ([tpl rangeOfString:@"k"].location != NSNotFound);
        fmt = uses24 ? @"HH:mm" : @"h:mm";
    });
    return fmt;
}

static NSDateFormatter *aw_cachedFormatter(NSString *key, NSString *format) {
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary dictionary]; });
    NSDateFormatter *f = [cache objectForKey:key];
    if (!f) {
        f = [[NSDateFormatter alloc] init];
        [f setDateFormat:format];
        [cache setObject:f forKey:key];
    }
    return f;
}

#pragma mark 农历（1900–2100）

static const unsigned int kAWLunarInfo[201] = {
    0x04bd8,0x04ae0,0x0a570,0x054d5,0x0d260,0x0d950,0x16554,0x056a0,0x09ad0,0x055d2,
    0x04ae0,0x0a5b6,0x0a4d0,0x0d250,0x1d255,0x0b540,0x0d6a0,0x0ada2,0x095b0,0x14977,
    0x04970,0x0a4b0,0x0b4b5,0x06a50,0x06d40,0x1ab54,0x02b60,0x09570,0x052f2,0x04970,
    0x06566,0x0d4a0,0x0ea50,0x06e95,0x05ad0,0x02b60,0x186e3,0x092e0,0x1c8d7,0x0c950,
    0x0d4a0,0x1d8a6,0x0b550,0x056a0,0x1a5b4,0x025d0,0x092d0,0x0d2b2,0x0a950,0x0b557,
    0x06ca0,0x0b550,0x15355,0x04da0,0x0a5b0,0x14573,0x052b0,0x0a9a8,0x0e950,0x06aa0,
    0x0aea6,0x0ab50,0x04b60,0x0aae4,0x0a570,0x05260,0x0f263,0x0d950,0x05b57,0x056a0,
    0x096d0,0x04dd5,0x04ad0,0x0a4d0,0x0d4d4,0x0d250,0x0d558,0x0b540,0x0b6a0,0x195a6,
    0x095b0,0x049b0,0x0a974,0x0a4b0,0x0b27a,0x06a50,0x06d40,0x0af46,0x0ab60,0x09570,
    0x04af5,0x04970,0x064b0,0x074a3,0x0ea50,0x06b58,0x05ac0,0x0ab60,0x096d5,0x092e0,
    0x0c960,0x0d954,0x0d4a0,0x0da50,0x07552,0x056a0,0x0abb7,0x025d0,0x092d0,0x0cab5,
    0x0a950,0x0b4a0,0x0baa4,0x0ad50,0x055d9,0x04ba0,0x0a5b0,0x15176,0x052b0,0x0a930,
    0x07954,0x06aa0,0x0ad50,0x05b52,0x04b60,0x0a6e6,0x0a4e0,0x0d260,0x0ea65,0x0d530,
    0x05aa0,0x076a3,0x096d0,0x04afb,0x04ad0,0x0a4d0,0x1d0b6,0x0d250,0x0d520,0x0dd45,
    0x0b5a0,0x056d0,0x055b2,0x049b0,0x0a577,0x0a4b0,0x0aa50,0x1b255,0x06d20,0x0ada0,
    0x14b63,0x09370,0x049f8,0x04970,0x064b0,0x168a6,0x0ea50,0x06b20,0x1a6c4,0x0aae0,
    0x0a2e0,0x0d2e3,0x0c960,0x0d557,0x0d4a0,0x0da50,0x05d55,0x056a0,0x0a6d0,0x055d4,
    0x052d0,0x0a9b8,0x0a950,0x0b4a0,0x0b6a6,0x0ad50,0x055a0,0x0aba4,0x0a5b0,0x052b0,
    0x0b273,0x06930,0x07337,0x06aa0,0x0ad50,0x14b55,0x04b60,0x0a570,0x054e4,0x0d160,
    0x0e968,0x0d520,0x0daa0,0x16aa6,0x056d0,0x04ae0,0x0a9d4,0x0a2d0,0x0d150,0x0f252,
    0x0d520
};

static NSInteger aw_lunarLeapMonth(NSInteger y) {
    if (y < 1900 || y > 2100) return 0;
    return (NSInteger)(kAWLunarInfo[y - 1900] & 0xf);
}

static NSInteger aw_lunarLeapDays(NSInteger y) {
    if (aw_lunarLeapMonth(y)) return (kAWLunarInfo[y - 1900] & 0x10000) ? 30 : 29;
    return 0;
}

static NSInteger aw_lunarMonthDays(NSInteger y, NSInteger m) {
    if (y < 1900 || y > 2100 || m < 1 || m > 12) return 29;
    return (kAWLunarInfo[y - 1900] & (0x10000 >> m)) ? 30 : 29;
}

static NSInteger aw_lunarYearDays(NSInteger y) {
    NSInteger sum = 348;
    for (unsigned int i = 0x8000; i > 0x8; i >>= 1) {
        sum += (kAWLunarInfo[y - 1900] & i) ? 1 : 0;
    }
    return sum + aw_lunarLeapDays(y);
}

static NSString *aw_lunarDayName(NSInteger d) {
    static NSArray *names = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        names = @[ @"初一", @"初二", @"初三", @"初四", @"初五", @"初六", @"初七", @"初八", @"初九", @"初十",
                   @"十一", @"十二", @"十三", @"十四", @"十五", @"十六", @"十七", @"十八", @"十九", @"二十",
                   @"廿一", @"廿二", @"廿三", @"廿四", @"廿五", @"廿六", @"廿七", @"廿八", @"廿九", @"三十" ];
    });
    if (d < 1 || d > 30) return @"";
    return [names objectAtIndex:(NSUInteger)(d - 1)];
}

static NSString *aw_lunarMonthName(NSInteger m) {
    static NSArray *names = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        names = @[ @"正月", @"二月", @"三月", @"四月", @"五月", @"六月", @"七月", @"八月", @"九月", @"十月", @"十一月", @"十二月" ];
    });
    if (m < 1 || m > 12) return @"";
    return [names objectAtIndex:(NSUInteger)(m - 1)];
}

NSString *AWLunarDateText(NSDate *date) {
    if (!date) date = [NSDate date];
    @autoreleasepool {
        NSCalendar *greg = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
        NSDateComponents *c = [greg components:NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay fromDate:date];
        NSInteger sy = c.year, sm = c.month, sd = c.day;
        if (sy < 1900 || sy > 2100) return @"";

        NSCalendar *utc = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
        utc.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
        NSDate *base = [utc dateWithEra:1 year:1900 month:1 day:31 hour:0 minute:0 second:0 nanosecond:0];
        NSDate *cur = [utc dateWithEra:1 year:sy month:sm day:sd hour:0 minute:0 second:0 nanosecond:0];
        NSInteger offset = (NSInteger)[[utc components:NSCalendarUnitDay fromDate:base toDate:cur options:0] day];
        if (offset < 0) return @"";

        NSInteger ly = 1900;
        NSInteger temp = 0;
        for (NSInteger i = 1900; i < 2101 && offset > 0; i++) {
            temp = aw_lunarYearDays(i);
            offset -= temp;
            ly = i;
        }
        if (offset < 0) {
            offset += temp;
            ly--;
        }

        NSInteger leap = aw_lunarLeapMonth(ly);
        BOOL isLeap = NO;
        NSInteger i = 1;
        for (i = 1; i < 13 && offset > 0; i++) {
            if (leap > 0 && i == leap + 1 && !isLeap) {
                --i;
                isLeap = YES;
                temp = aw_lunarLeapDays(ly);
            } else {
                temp = aw_lunarMonthDays(ly, i);
            }
            if (isLeap && i == leap + 1) isLeap = NO;
            offset -= temp;
        }
        if (offset == 0 && leap > 0 && i == leap + 1) {
            if (isLeap) {
                isLeap = NO;
            } else {
                isLeap = YES;
                --i;
            }
        }
        if (offset < 0) {
            offset += temp;
            --i;
        }
        NSInteger lm = i;
        NSInteger ld = offset + 1;
        if (lm < 1 || lm > 12 || ld < 1 || ld > 30) return @"";

        static NSArray *gan = nil;
        static NSArray *zhi = nil;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            gan = @[ @"甲", @"乙", @"丙", @"丁", @"戊", @"己", @"庚", @"辛", @"壬", @"癸" ];
            zhi = @[ @"子", @"丑", @"寅", @"卯", @"辰", @"巳", @"午", @"未", @"申", @"酉", @"戌", @"亥" ];
        });
        NSInteger gz = (ly - 4) % 60;
        if (gz < 0) gz += 60;
        NSString *gzName = [NSString stringWithFormat:@"%@%@",
                            [gan objectAtIndex:(NSUInteger)(gz % 10)],
                            [zhi objectAtIndex:(NSUInteger)(gz % 12)]];
        return [NSString stringWithFormat:@"%@年%@%@%@", gzName, isLeap ? @"闰" : @"", aw_lunarMonthName(lm), aw_lunarDayName(ld)];
    }
}

NSString *AWLongDateText(NSDate *date) {
    if (!date) date = [NSDate date];
    if (aw_isChineseLocale()) {
        NSString *base = [aw_cachedFormatter(@"date.long.zh", @"M月d日EEE") stringFromDate:date];
        NSString *lunar = AWLunarDateText(date);
        return lunar.length > 0 ? [NSString stringWithFormat:@"%@ · %@", base, lunar] : base;
    }
    static NSString *tpl = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        tpl = [NSDateFormatter dateFormatFromTemplate:@"MMM d EEE" options:0 locale:[NSLocale currentLocale]] ?: @"MMM d EEE";
    });
    return [aw_cachedFormatter(@"date.long.en", tpl) stringFromDate:date];
}

NSString *AWShortDateText(NSDate *date) {
    if (!date) date = [NSDate date];
    if (aw_isChineseLocale()) {
        return [aw_cachedFormatter(@"date.short.zh", @"M月d日 EEE") stringFromDate:date];
    }
    static NSString *tpl = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        tpl = [NSDateFormatter dateFormatFromTemplate:@"EEE MMM d" options:0 locale:[NSLocale currentLocale]] ?: @"EEE MMM d";
    });
    return [aw_cachedFormatter(@"date.short.en", tpl) stringFromDate:date];
}

NSString *AWDateTextForStyle(NSInteger style, NSDate *date) {
    if (style == 2) return nil;
    if (style == 1) return AWShortDateText(date);
    return AWLongDateText(date);
}

#pragma mark - 路径

NSString *AWAppSupportDir(void) {
    return @"/var/mobile/Library/Application Support/AODWake";
}

NSString *AWEnsureDirectory(NSString *path) {
    if (path.length == 0) return path;
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (!([fm fileExistsAtPath:path isDirectory:&isDir] && isDir)) {
        [fm createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil error:NULL];
    }
    return path;
}

#pragma mark - 电池

void AWEnsureBatteryMonitoring(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        [UIDevice currentDevice].batteryMonitoringEnabled = YES;
    });
}

BOOL AWIsCharging(void) {
    UIDeviceBatteryState st = [UIDevice currentDevice].batteryState;
    return (st == UIDeviceBatteryStateCharging || st == UIDeviceBatteryStateFull);
}

float AWBatteryLevel(void) {
    float lv = [UIDevice currentDevice].batteryLevel;
    return (lv < 0.0f) ? -1.0f : lv;
}

#pragma mark - 进程 / App Store 修复

void AWKillProcess(const char *name) {
    if (!name) return;
    pid_t pid = 0;
    char *const args[] = { (char *)"killall", (char *)"-9", (char *)name, NULL };
    posix_spawn(&pid, "/usr/bin/killall", NULL, NULL, args, NULL);
}

void AWRepairAppStore(void) {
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
    // 不清除 App Store 的偏好/账号文件，避免把已登录状态也清掉
    NSArray *procs = @[ @"AppStore", @"appstored", @"itunesstored", @"storeassetd", @"appstoreagent" ];
    for (NSString *name in procs) {
        AWKillProcess([name UTF8String]);
    }
    AWLog(@"App Store repaired: caches cleared, services restarted");
}

#pragma mark - 安全启动守护 / 诊断日志（v5.2）

static NSString *const kAWGuardDir = @"/var/mobile/Library/AODWake";

static NSString *AWGuardDirPath(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:kAWGuardDir]) {
        [fm createDirectoryAtPath:kAWGuardDir withIntermediateDirectories:YES attributes:nil error:NULL];
    }
    return kAWGuardDir;
}

void AWDiagLog(NSString *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    if (msg.length == 0) return;
    @try {
        NSString *path = [AWGuardDirPath() stringByAppendingPathComponent:@"diag.log"];
        NSDateFormatter *df = [[NSDateFormatter alloc] init];
        df.dateFormat = @"MM-dd HH:mm:ss";
        NSString *line = [NSString stringWithFormat:@"[%@] %@\n", [df stringFromDate:[NSDate date]], msg];
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (!fh) {
            [line writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        } else {
            [fh seekToEndOfFile];
            [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
            [fh closeFile];
        }
    } @catch (__unused NSException *e) { }
}

BOOL AWSafeBootActive(void) {
    return [[NSFileManager defaultManager] fileExistsAtPath:[kAWGuardDir stringByAppendingPathComponent:@"safeboot"]];
}

void AWClearSafeBoot(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:[kAWGuardDir stringByAppendingPathComponent:@"safeboot"] error:NULL];
    [fm removeItemAtPath:[kAWGuardDir stringByAppendingPathComponent:@"bootstate"] error:NULL];
    [fm removeItemAtPath:[kAWGuardDir stringByAppendingPathComponent:@"bootfails"] error:NULL];
    AWDiagLog(@"safeboot cleared by user");
}

static NSString *const kAWPluginVersion = @"5.11.0";

/// 上电记录：上次启动若在 6 秒内崩溃/被杀（bootstate 停留在 pending），本次启动自动进入安全启动（关闭新功能）。
/// 稳定运行 6 秒后把 bootstate 写回 ok 并把失败计数清零。
/// 新版本首次启动会清掉旧版本留下的安全启动/失败记录，给新版本一次干净的启动机会。
void AWBootGuardBegin(void) {
    @try {
        NSString *dir = AWGuardDirPath();
        NSString *statePath = [dir stringByAppendingPathComponent:@"bootstate"];
        NSString *failsPath = [dir stringByAppendingPathComponent:@"bootfails"];
        NSString *sbPath = [dir stringByAppendingPathComponent:@"safeboot"];
        NSString *verPath = [dir stringByAppendingPathComponent:@"marker"];
        NSFileManager *fm = [NSFileManager defaultManager];

        NSString *oldVer = [NSString stringWithContentsOfFile:verPath encoding:NSUTF8StringEncoding error:NULL];
        if (![oldVer isEqualToString:kAWPluginVersion]) {
            [fm removeItemAtPath:sbPath error:NULL];
            [fm removeItemAtPath:statePath error:NULL];
            [fm removeItemAtPath:failsPath error:NULL];
            [kAWPluginVersion writeToFile:verPath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            AWDiagLog(@"new build %@ (from %@) -> guard state reset", kAWPluginVersion, oldVer ?: @"none");
        }

        NSString *prev = [NSString stringWithContentsOfFile:statePath encoding:NSUTF8StringEncoding error:NULL];
        int fails = 0;
        if ([prev isEqualToString:@"pending"]) {
            fails = [[NSString stringWithContentsOfFile:failsPath encoding:NSUTF8StringEncoding error:NULL] intValue] + 1;
            [@"1" writeToFile:sbPath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
            AWDiagLog(@"previous boot did not stabilize -> safe boot ON (fails=%d)", fails);
        } else {
            fails = 0;
        }
        [[NSString stringWithFormat:@"%d", fails] writeToFile:failsPath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        [@"pending" writeToFile:statePath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        AWDiagLog(@"boot begin (safeBoot=%d prev=%@)", AWSafeBootActive(), prev ?: @"none");

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            @try {
                [@"ok" writeToFile:statePath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
                [@"0" writeToFile:failsPath atomically:YES encoding:NSUTF8StringEncoding error:NULL];
                AWDiagLog(@"boot stable (survived 6s)");
            } @catch (__unused NSException *e) { }
        });
    } @catch (__unused NSException *e) { }
}
