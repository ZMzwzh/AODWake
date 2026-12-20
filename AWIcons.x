// AWIcons.x — v5.7 自带图标引擎（不依赖 SnowBoard / Anemone）
// 在 SpringBoard 的 SBIconImageView 上叠加官方图标：
//   /Library/Themes/AODWake iOS27 Icons.theme/IconBundles/<CFBundleIdentifier>.png
// 取不到 bundle id 或没有对应图标时保持系统原样，不藏原图标、不改布局。
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "AWPrefs.h"

#define AW_ICON_DIR "/Library/Themes/AODWake iOS27 Icons.theme/IconBundles"
static const NSInteger kAWIconOverlayTag = 8831;
static NSMutableDictionary *gAWIconCache = nil;
static BOOL sAWIconLogged = NO;

static BOOL AWIconsOn(void) {
    return !AWSafeBootActive() && AWPrefBool(@"IconPackEnabled", YES);
}

static NSString *AWBundleIDForIconView(UIView *iv) {
    NSString *bid = nil;
    @try {
        id icon = [iv valueForKey:@"icon"];
        if (!icon) return nil;
        SEL s1 = NSSelectorFromString(@"applicationBundleID");
        if ([icon respondsToSelector:s1]) {
            id v = ((id (*)(id, SEL))objc_msgSend)(icon, s1);
            if ([v isKindOfClass:[NSString class]] && [(NSString *)v length] > 0) bid = v;
        }
        if (bid.length == 0) {
            SEL s2 = NSSelectorFromString(@"leafIdentifier");
            if ([icon respondsToSelector:s2]) {
                id v = ((id (*)(id, SEL))objc_msgSend)(icon, s2);
                if ([v isKindOfClass:[NSString class]] && [(NSString *)v length] > 0) bid = v;
            }
        }
    } @catch (__unused NSException *e) {
        bid = nil;
    }
    return bid;
}

static UIImage *AWIconImageForBundleID(NSString *bid) {
    if (bid.length == 0) return nil;
    if (!gAWIconCache) gAWIconCache = [NSMutableDictionary dictionary];
    id cached = [gAWIconCache objectForKey:bid];
    if (cached) return (cached == [NSNull null]) ? nil : (UIImage *)cached;
    NSString *path = [NSString stringWithFormat:@"%s/%@.png", AW_ICON_DIR, bid];
    UIImage *img = [UIImage imageWithContentsOfFile:path];
    if (img) {
        [gAWIconCache setObject:img forKey:bid];
    } else {
        [gAWIconCache setObject:[NSNull null] forKey:bid];
    }
    return img;
}

static void AWIconsApply(UIView *iv) {
    if (!iv) return;
    UIImageView *overlay = (UIImageView *)[iv viewWithTag:kAWIconOverlayTag];
    if (!AWIconsOn()) {
        if (overlay) overlay.hidden = YES;
        return;
    }
    UIImage *img = AWIconImageForBundleID(AWBundleIDForIconView(iv));
    if (!img) {
        if (overlay) overlay.hidden = YES;
        return;
    }
    if (!overlay) {
        overlay = [[UIImageView alloc] initWithFrame:iv.bounds];
        overlay.tag = kAWIconOverlayTag;
        overlay.contentMode = UIViewContentModeScaleAspectFit;
        overlay.userInteractionEnabled = NO;
        overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [iv addSubview:overlay];
        if (!sAWIconLogged) {
            sAWIconLogged = YES;
            AWDiagLog(@"icon engine active: SBIconImageView=%@", NSStringFromClass([iv class]));
        }
    }
    if (!CGRectEqualToRect(overlay.frame, iv.bounds)) overlay.frame = iv.bounds;
    if (overlay.image != img) overlay.image = img;
    // v5.8：无论原图什么形状，桌面统一裁成 iOS 17 风格圆角（圆角半径 ≈ 边长 22.37%）
    CGFloat radius = CGRectGetWidth(iv.bounds) * 0.275;   // v5.10：圆角再大一点，更接近 iOS 17 观感
    if (fabs(overlay.layer.cornerRadius - radius) > 0.15) overlay.layer.cornerRadius = radius;
    overlay.layer.masksToBounds = YES;
    overlay.hidden = NO;
}

%hook SBIconImageView

- (void)setIcon:(id)icon {
    %orig;
    AWIconsApply((UIView *)self);
}

- (void)layoutSubviews {
    %orig;
    AWIconsApply((UIView *)self);
}

%end