#import "AWPrefs.h"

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
        f = [UIFont fontWithName:name size:size];
    }
    if (!f) f = [UIFont systemFontOfSize:size weight:UIFontWeightUltraLight];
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

NSString *AWLongDateText(NSDate *date) {
    if (!date) date = [NSDate date];
    if (aw_isChineseLocale()) {
        return [aw_cachedFormatter(@"date.long.zh", @"M月d日 EEEE") stringFromDate:date];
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
