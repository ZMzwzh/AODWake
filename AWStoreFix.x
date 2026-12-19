// AWStoreFix.m — 只注入 App Store / appstored / itunesstored 的轻量「版本伪装」
// 目的：让 App Store 认为设备系统是新版本（默认 18.0），从而允许登录/下载较高版本要求的 App。
// 只影响这些进程里对 UIDevice / NSProcessInfo 版本号的读取，不改真实系统，也不影响其他 App。
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>

static NSString *AWStoreFakeVersionString(void) {
    CFPreferencesAppSynchronize(CFSTR("com.qwenwork.aodwake"));
    Boolean exists = false;
    Boolean en = CFPreferencesGetAppBooleanValue(CFSTR("StoreSpoofEnabled"), CFSTR("com.qwenwork.aodwake"), &exists);
    if (exists && !en) return nil;
    CFPropertyListRef raw = CFPreferencesCopyAppValue(CFSTR("StoreSpoofVersion"), CFSTR("com.qwenwork.aodwake"));
    NSString *ver = nil;
    if (raw != NULL) {
        if (CFGetTypeID(raw) == CFStringGetTypeID()) ver = [(__bridge NSString *)raw copy];
        CFRelease(raw);
    }
    if (ver.length == 0) ver = @"18.0";
    return ver;
}

static BOOL AWStoreParseVersion(NSOperatingSystemVersion *out) {
    NSString *s = AWStoreFakeVersionString();
    if (!s || out == NULL) return NO;
    NSArray *parts = [s componentsSeparatedByString:@"."];
    NSInteger major = parts.count > 0 ? [[parts objectAtIndex:0] integerValue] : 18;
    NSInteger minor = parts.count > 1 ? [[parts objectAtIndex:1] integerValue] : 0;
    NSInteger patch = parts.count > 2 ? [[parts objectAtIndex:2] integerValue] : 0;
    out->majorVersion = major;
    out->minorVersion = minor;
    out->patchVersion = patch;
    return YES;
}

%hook UIDevice

- (NSString *)systemVersion {
    NSString *s = AWStoreFakeVersionString();
    if (s) return s;
    return %orig;
}

%end

%hook NSProcessInfo

- (NSOperatingSystemVersion)operatingSystemVersion {
    NSOperatingSystemVersion v = { 0, 0, 0 };
    if (AWStoreParseVersion(&v)) return v;
    return %orig;
}

- (BOOL)isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion)version {
    NSOperatingSystemVersion fake = { 0, 0, 0 };
    if (AWStoreParseVersion(&fake)) {
        if (fake.majorVersion != version.majorVersion) return fake.majorVersion > version.majorVersion;
        if (fake.minorVersion != version.minorVersion) return fake.minorVersion > version.minorVersion;
        return fake.patchVersion >= version.patchVersion;
    }
    return %orig(version);
}

%end
