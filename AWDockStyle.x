// AWDockStyle.x — v5.2
// 1) 底部 iPad 风格大 Dock：隐藏系统 Dock 的全部背景/阴影/模糊子视图，换成自绘圆角毛玻璃，彻底去掉原阴影
// 2) 主屏与锁屏横屏：放开 SpringBoard 主屏/锁屏控制器的旋转限制（iPhone 6 默认被锁竖屏）
// 3) 安全启动时整体跳过（退回系统原生），并加防重入/防循环保护
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import "AWPrefs.h"

static const NSInteger kAWDockBackgroundTag = 8801;
static const char *kAWOrigHiddenAssoc = "AWOrigHiddenAssoc";
static const char *kAWOrigShadowOpacityAssoc = "AWOrigShadowOpacityAssoc";
static BOOL sAWDockBusy = NO;
static BOOL sAWDockLogged = NO;

static BOOL AWDockEnabled(void) {
    return !AWSafeBootActive() && AWPrefBool(@"DockStyleEnabled", YES);
}

static BOOL AWLandscapeEnabled(void) {
    return !AWSafeBootActive() && AWPrefBool(@"LandscapeEnabled", YES);
}

// 系统“外观件”类名关键字：背景、阴影、模糊、遮罩、壁纸反射等
static BOOL AWDockChromeClass(Class c) {
    NSString *n = NSStringFromClass(c);
    if (n.length == 0) return NO;
    if ([n rangeOfString:@"IconList"].location != NSNotFound) return NO;   // 图标列表整体保留
    if ([n rangeOfString:@"Icon"].location != NSNotFound) return NO;       // 任何图标类都不动
    NSArray *keys = @[ @"Background", @"Shadow", @"Blur", @"Backdrop", @"Mask", @"Reflection", @"Wallpaper", @"Gradient" ];
    for (NSString *k in keys) {
        if ([n rangeOfString:k].location != NSNotFound) return YES;
    }
    return NO;
}

static void AWHideDockChrome(UIView *v, BOOL hide) {
    if (!v) return;
    NSArray *subs = [v.subviews copy];
    for (UIView *sv in subs) {
        if (sv.tag == kAWDockBackgroundTag) continue;
        if (!AWDockChromeClass([sv class])) continue;
        if (hide) {
            if (sv.hidden == NO) {
                objc_setAssociatedObject(sv, kAWOrigHiddenAssoc, @(1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            if (!sv.hidden) sv.hidden = YES;
            if (sv.alpha != 0.0) sv.alpha = 0.0;
        } else if (objc_getAssociatedObject(sv, kAWOrigHiddenAssoc)) {
            sv.hidden = NO;
            sv.alpha = 1.0;
            objc_setAssociatedObject(sv, kAWOrigHiddenAssoc, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        AWHideDockChrome(sv, hide);
    }
}

static UIView *AWDockBackgroundView(UIView *dock) {
    if (!dock) return nil;
    UIView *bg = [dock viewWithTag:kAWDockBackgroundTag];
    if (bg) return bg;
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
    blur.tag = kAWDockBackgroundTag;
    blur.userInteractionEnabled = NO;
    blur.clipsToBounds = YES;
    blur.layer.masksToBounds = YES;
    blur.layer.borderWidth = 0.7;
    blur.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.14].CGColor;
    blur.layer.shadowOpacity = 0.0;
    [dock insertSubview:blur atIndex:0];
    return blur;
}

static void AWDockApplyStyle(UIView *dock) {
    if (!dock) return;
    if (sAWDockBusy) return;
    BOOL safe = AWSafeBootActive();
    if (safe) return;   // 安全启动：完全不碰 Dock

    sAWDockBusy = YES;
    @try {
        BOOL enabled = AWDockEnabled();
        UIView *bg = [dock viewWithTag:kAWDockBackgroundTag];

        if (!enabled) {
            AWHideDockChrome(dock, NO);
            if (bg) bg.hidden = YES;
            NSNumber *origShadow = objc_getAssociatedObject(dock, kAWOrigShadowOpacityAssoc);
            if (origShadow) {
                dock.layer.shadowOpacity = [origShadow floatValue];
                objc_setAssociatedObject(dock, kAWOrigShadowOpacityAssoc, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            return;
        }

        if (!sAWDockLogged) {
            sAWDockLogged = YES;
            NSMutableString *names = [NSMutableString string];
            for (UIView *sv in dock.subviews) {
                [names appendFormat:@"%@ ", NSStringFromClass([sv class])];
            }
            AWDiagLog(@"dock style on: bounds=%@ subviews=%@", NSStringFromCGRect(dock.bounds), names);
        }

        // 去掉 Dock 自身可能带的投影
        if (!objc_getAssociatedObject(dock, kAWOrigShadowOpacityAssoc)) {
            objc_setAssociatedObject(dock, kAWOrigShadowOpacityAssoc, @(dock.layer.shadowOpacity), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (dock.backgroundColor != [UIColor clearColor]) dock.backgroundColor = [UIColor clearColor];
        if (dock.layer.shadowOpacity != 0.0) dock.layer.shadowOpacity = 0.0;
        if (dock.layer.shadowRadius != 0.0) dock.layer.shadowRadius = 0.0;
        dock.layer.shadowOffset = CGSizeZero;
        if (dock.layer.shadowPath != nil) dock.layer.shadowPath = nil;

        AWHideDockChrome(dock, YES);

        bg = AWDockBackgroundView(dock);
        if (!bg) return;
        if (bg.hidden) bg.hidden = NO;

        CGRect b = dock.bounds;
        CGFloat insetX = 7.0;
        CGFloat insetY = 2.0;
        CGRect frame = CGRectMake(insetX, insetY, b.size.width - insetX * 2.0, b.size.height - insetY * 2.0);
        if (frame.size.width < 40.0 || frame.size.height < 20.0) {
            bg.hidden = YES;
            return;
        }
        if (!CGRectEqualToRect(bg.frame, frame)) bg.frame = frame;
        CGFloat radius = MIN(34.0, frame.size.height * 0.5);
        if (fabs(bg.layer.cornerRadius - radius) > 0.1) bg.layer.cornerRadius = radius;
        // 仅在确实不在最底层时才调整层级，避免在 layoutSubviews 里反复触发重新布局
        NSArray *subs = dock.subviews;
        if (subs.count > 0 && [subs objectAtIndex:0] != bg) {
            [dock sendSubviewToBack:bg];
        }
    } @catch (__unused NSException *e) {
    }
    sAWDockBusy = NO;
}

%hook SBDockView

- (void)layoutSubviews {
    %orig;
    AWDockApplyStyle((UIView *)self);
}

- (void)didMoveToWindow {
    %orig;
    AWDockApplyStyle((UIView *)self);
}

%end

#pragma mark - 主屏 / 锁屏 横屏旋转

%hook SBHomeScreenViewController

- (BOOL)shouldAutorotate {
    if (AWLandscapeEnabled()) return YES;
    return %orig;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    if (AWLandscapeEnabled()) return UIInterfaceOrientationMaskAllButUpsideDown;
    return %orig;
}

%end

%hook SBLockScreenViewControllerBase

- (BOOL)shouldAutorotate {
    if (AWLandscapeEnabled()) return YES;
    return %orig;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    if (AWLandscapeEnabled()) return UIInterfaceOrientationMaskAllButUpsideDown;
    return %orig;
}

%end

%hook SBLockScreenViewController

- (BOOL)shouldAutorotate {
    if (AWLandscapeEnabled()) return YES;
    return %orig;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    if (AWLandscapeEnabled()) return UIInterfaceOrientationMaskAllButUpsideDown;
    return %orig;
}

%end