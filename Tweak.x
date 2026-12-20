#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dispatch/dispatch.h>

#import "AWLockScreenPresenter.h"
#import "AWPrefs.h"

// 说明：
// AODWake 4.0 只保留「iOS 16 风格锁屏」：自定义壁纸图库、铺满宽度的粗体大时钟、农历日期行、
// 电池 / 日历 / 天气小组件、景深前景、切换与开屏动画。全天候显示（AOD）已按需求移除，
// 不再拦截背光，不再有常亮界面。
//
// SBFLockScreenDateView 是锁屏时钟/日期容器，布局变化时通知呈现层重新对齐与扫描。

// v5.1：整个原生日期/时间容器在布局与入窗时同步隐藏，不再等心跳去逐个找标签，
// 也不再会在系统每次重排后重新露出来（setHidden 兜底）。
static void AWHideNativeDateViewIfNeeded(UIView *v) {
    if (!v) return;
    if (AWSafeBootActive()) return;   // 安全启动：退回 5.0 行为
    if (!AWPrefBool(@"LockOverlayEnabled", YES)) return;
    if (v.window == nil) return;
    if (!v.hidden) v.hidden = YES;
}

%hook SBFLockScreenDateView

- (void)layoutSubviews {
    %orig;
    AWHideNativeDateViewIfNeeded((UIView *)self);
    [[AWLockScreenPresenter sharedPresenter] noteLockScreenLayout];
}

- (void)didMoveToWindow {
    %orig;
    AWHideNativeDateViewIfNeeded((UIView *)self);
    [[AWLockScreenPresenter sharedPresenter] noteLockScreenLayout];
}

- (void)setHidden:(BOOL)hidden {
    UIView *v = (UIView *)self;
    if (!hidden && v.window != nil && !AWSafeBootActive() && AWPrefBool(@"LockOverlayEnabled", YES)) {
        hidden = YES;   // 系统想重新显示原生时钟时拦住
    }
    %orig(hidden);
}

%end

// 流畅模式：把 SpringBoard 内的常规 UIView 动画时长缩短到 0.65 倍（不碰 App 进程）
// iOS 27 风格动画（v5.6，默认开）：把常规 UIView 动画替换为 Liquid Glass 式弹性 spring 动画
// （damping 0.78、无初始速度；只处理 0.05~1.2s 的常规时长，避免影响长动画；流畅模式优先）。
static BOOL AWAnimIOS27On(void) {
    return !AWSafeBootActive() && AWPrefBool(@"IOS27AnimationsEnabled", YES) && !AWPrefBool(@"SmoothMode", NO);
}

static BOOL AWDurationSpringEligible(NSTimeInterval duration) {
    return (duration > 0.05 && duration < 1.2);
}

// v5.11：锁屏控制器即将消失/出现 —— 立即隐藏自定义时钟（除锁屏外任何地方都不显示）
%hook SBLockScreenViewController
- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    [[AWLockScreenPresenter sharedPresenter] noteLockScreenWillDisappear];
}
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    [[AWLockScreenPresenter sharedPresenter] noteLockScreenWillAppear];
}
%end

%hook SBLockScreenViewControllerBase
- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    [[AWLockScreenPresenter sharedPresenter] noteLockScreenWillDisappear];
}
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    [[AWLockScreenPresenter sharedPresenter] noteLockScreenWillAppear];
}
%end

%hook UIView

+ (void)animateWithDuration:(NSTimeInterval)duration animations:(void (^)(void))animations {
    if (AWPrefBool(@"SmoothMode", NO)) {
        duration *= 0.65;
        %orig(duration, animations);
        return;
    }
    if (AWAnimIOS27On() && animations && AWDurationSpringEligible(duration)) {
        [self animateWithDuration:duration
                            delay:0.0
           usingSpringWithDamping:0.78
            initialSpringVelocity:0.0
                          options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                       animations:animations
                       completion:nil];
        return;
    }
    %orig(duration, animations);
}

+ (void)animateWithDuration:(NSTimeInterval)duration animations:(void (^)(void))animations completion:(void (^)(BOOL))completion {
    if (AWPrefBool(@"SmoothMode", NO)) {
        duration *= 0.65;
        %orig(duration, animations, completion);
        return;
    }
    if (AWAnimIOS27On() && animations && AWDurationSpringEligible(duration)) {
        [self animateWithDuration:duration
                            delay:0.0
           usingSpringWithDamping:0.78
            initialSpringVelocity:0.0
                          options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                       animations:animations
                       completion:completion];
        return;
    }
    %orig(duration, animations, completion);
}

+ (void)animateWithDuration:(NSTimeInterval)duration
                      delay:(NSTimeInterval)delay
                    options:(UIViewAnimationOptions)options
                 animations:(void (^)(void))animations
                 completion:(void (^)(BOOL))completion {
    if (AWPrefBool(@"SmoothMode", NO)) {
        duration *= 0.65;
        delay *= 0.65;
        %orig(duration, delay, options, animations, completion);
        return;
    }
    if (AWAnimIOS27On() && animations && AWDurationSpringEligible(duration)) {
        // 去掉原曲线位（spring 动画忽略曲线），保留其余 options（BeginFromCurrentState / AllowUserInteraction 等）
        UIViewAnimationOptions o = options;
        o &= ~(UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionCurveLinear);
        [self animateWithDuration:duration
                            delay:delay
           usingSpringWithDamping:0.78
            initialSpringVelocity:0.0
                          options:o
                       animations:animations
                       completion:completion];
        return;
    }
    %orig(duration, delay, options, animations, completion);
}

%end

__attribute__((constructor)) static void aodwake_init(void) {
    @autoreleasepool {
        // 安全启动守护：上一次启动若未稳定运行 6 秒，本次自动降级（关闭 5.1 新功能），避免反复进安全模式
        AWBootGuardBegin();
        // 延迟到主线程启动呈现器（此时 SpringBoard 的 RunLoop 已就绪）
        dispatch_async(dispatch_get_main_queue(), ^{
            [[AWLockScreenPresenter sharedPresenter] start];
        });
    }
}
