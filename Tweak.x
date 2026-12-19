#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dispatch/dispatch.h>
#import <math.h>

#import "AODWakeManager.h"
#import "AWLockScreenPresenter.h"

// 说明：
// 本插件（AODWake 2.0，已合并 WallX 锁屏壁纸）注入 SpringBoard，包含两条主线：
//   1) AOD 常亮 + 熄屏拦截：iPhone 6 是 LCD 屏，没有 OLED 的低功耗常显硬件，
//      所以在系统请求熄屏时把背光替换为极低的环境亮度，并显示黑底时钟（AODWakeManager）。
//   2) iOS 16 风格锁屏：多壁纸图库、长按切换、字体/颜色/日期自定、小组件、景深（AWLockScreenPresenter）。
//
// SpringBoard 的 SBBacklightController 在 iOS 12 上负责背光：
//   - -_animateBacklightToFactor:duration:source:silently:completion:   背光渐变（熄屏时 factor 为 0）
//   - -setBacklightFactor:source:                                       直接设置背光系数
//   - -turnOnScreenFullyWithBacklightSource:                            唤醒并完全点亮屏幕
// SBFLockScreenDateView 是锁屏时钟/日期容器，布局变化时通知呈现层重新对齐。

%hook SBBacklightController

- (void)_animateBacklightToFactor:(float)factor
                         duration:(double)duration
                           source:(long long)source
                         silently:(BOOL)silently
                       completion:(id)completion {
    AODWakeManager *manager = [AODWakeManager sharedManager];
    BOOL hijacked = NO;
    if (![manager isInsideHijackedCall]) {
        float adjusted = [manager adjustedBacklightFactorForRequestedFactor:factor];
        if (fabsf(adjusted - factor) > 0.001f) {
            factor = adjusted;
            hijacked = YES;
        }
    }
    if (hijacked) {
        [manager setInsideHijackedCall:YES];
    }
    %orig(factor, duration, source, silently, completion);
    if (hijacked) {
        [manager setInsideHijackedCall:NO];
    }
}

- (void)setBacklightFactor:(float)factor source:(long long)source {
    AODWakeManager *manager = [AODWakeManager sharedManager];
    BOOL hijacked = NO;
    if (![manager isInsideHijackedCall]) {
        float adjusted = [manager adjustedBacklightFactorForRequestedFactor:factor];
        if (fabsf(adjusted - factor) > 0.001f) {
            factor = adjusted;
            hijacked = YES;
        }
    }
    if (hijacked) {
        [manager setInsideHijackedCall:YES];
    }
    %orig(factor, source);
    if (hijacked) {
        [manager setInsideHijackedCall:NO];
    }
}

- (void)turnOnScreenFullyWithBacklightSource:(long long)source {
    [[AODWakeManager sharedManager] noteScreenFullyOn];
    %orig(source);
}

%end

%hook SBFLockScreenDateView

- (void)layoutSubviews {
    %orig;
    [[AWLockScreenPresenter sharedPresenter] noteLockScreenLayout];
}

%end

__attribute__((constructor)) static void aodwake_init(void) {
    @autoreleasepool {
        // 延迟到主线程启动呈现器（此时 SpringBoard 的 RunLoop 已就绪）
        dispatch_async(dispatch_get_main_queue(), ^{
            [[AWLockScreenPresenter sharedPresenter] start];
        });
    }
}
