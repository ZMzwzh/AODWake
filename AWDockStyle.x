// AWDockStyle.x — v5.5
// 回到 5.0 已验证“Dock 可见”的实现：只把类名含 Background 的原生 Dock 背景子视图 alpha 置 0，
// 再在底层(index 0)放自绘圆角毛玻璃；另外只做“零副作用”的去阴影：Dock 自身 layer.shadowOpacity = 0。
// v5.5 移除了 5.1 的“隐藏所有背景/阴影/模糊/遮罩子视图”逻辑（疑似导致 Dock 图标被一起藏掉）。
// 横屏旋转仍为实验开关（默认关）。
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import "AWPrefs.h"

static const NSInteger kAWDockBackgroundTag = 8801;
static const char *kAWOrigShadowOpacityAssoc = "AWOrigShadowOpacityAssoc";
static BOOL sAWDockBusy = NO;
static BOOL sAWDockLogged = NO;

static BOOL AWDockEnabled(void) {
    return !AWSafeBootActive() && AWPrefBool(@"DockStyleEnabled", YES);
}

static BOOL AWLandscapeEnabled(void) {
    return !AWSafeBootActive() && AWPrefBool(@"LandscapeEnabled", NO);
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
    if (AWSafeBootActive()) return;   // 安全启动：完全不碰 Dock

    sAWDockBusy = YES;
    @try {
        BOOL enabled = AWDockEnabled();
        NSArray *subs = [dock.subviews copy];

        // 只处理“Background”类子视图（5.0 行为）：开启时透明，关闭时恢复
        for (UIView *v in subs) {
            if (v.tag == kAWDockBackgroundTag) continue;
            NSString *cn = NSStringFromClass([v class]);
            if ([cn rangeOfString:@"Background"].location != NSNotFound) {
                CGFloat want = enabled ? 0.0 : 1.0;
                if (v.alpha != want) v.alpha = want;
            }
        }

        UIView *bg = [dock viewWithTag:kAWDockBackgroundTag];
        if (!enabled) {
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
            for (UIView *sv in subs) {
                [names appendFormat:@"%@ ", NSStringFromClass([sv class])];
            }
            AWDiagLog(@"dock style on: bounds=%@ subviews=%@", NSStringFromCGRect(dock.bounds), names);
        }

        // 零副作用去阴影：只改 Dock 自身 layer 的阴影参数（不重排、不动子视图层级）
        if (!objc_getAssociatedObject(dock, kAWOrigShadowOpacityAssoc)) {
            objc_setAssociatedObject(dock, kAWOrigShadowOpacityAssoc, @(dock.layer.shadowOpacity), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (dock.layer.shadowOpacity != 0.0) dock.layer.shadowOpacity = 0.0;
        if (dock.layer.shadowRadius != 0.0) dock.layer.shadowRadius = 0.0;
        if (dock.layer.shadowOffset.width != 0.0 || dock.layer.shadowOffset.height != 0.0) {
            dock.layer.shadowOffset = CGSizeZero;
        }
        if (dock.layer.shadowPath != nil) dock.layer.shadowPath = nil;

        bg = AWDockBackgroundView(dock);
        if (!bg) return;
        if (bg.hidden) bg.hidden = NO;

        CGRect b = dock.bounds;
        CGFloat insetX = 8.0;
        CGFloat insetY = 4.0;
        CGRect frame = CGRectMake(insetX, insetY, b.size.width - insetX * 2.0, b.size.height - insetY * 2.0);
        if (frame.size.width < 40.0 || frame.size.height < 20.0) {
            bg.hidden = YES;
            return;
        }
        if (!CGRectEqualToRect(bg.frame, frame)) bg.frame = frame;
        CGFloat radius = MIN(30.0, frame.size.height * 0.5);
        if (fabs(bg.layer.cornerRadius - radius) > 0.1) bg.layer.cornerRadius = radius;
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

#pragma mark - 主屏 / 锁屏 横屏旋转（实验开关，默认关）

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