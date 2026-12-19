#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>

#import "AODWakeManager.h"

// 说明：
// iPhone 6（LCD 屏）没有 OLED 的「低功耗常显」硬件，所以这里的 AOD 采用「接管熄屏 → 保持极低背光 →
// 全屏黑色叠加层显示时钟/日期/电量」的方式模拟；屏幕真正熄灭（黑屏）时触控芯片不工作，
// 因此「双击屏幕唤醒」只在 AOD 常亮画面下有效，按下 Home / 电源键仍走系统原生唤醒。
//
// SpringBoard 的 SBBacklightController 在 iOS 12 上负责背光：
//   - -_animateBacklightToFactor:duration:source:silently:completion:   背光渐变（熄屏时 factor 为 0）
//   - -setBacklightFactor:source:                                       直接设置背光系数
//   - -turnOnScreenFullyWithBacklightSource:                            唤醒并完全点亮屏幕
// 前两个入口在「请求熄屏且满足 AOD 条件」时被替换为环境亮度系数；第三个入口通知管理器结束 AOD。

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
