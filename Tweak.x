#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dispatch/dispatch.h>

#import "AWLockScreenPresenter.h"

// 说明：
// AODWake 4.0 只保留「iOS 16 风格锁屏」：自定义壁纸图库、铺满宽度的粗体大时钟、农历日期行、
// 电池 / 日历 / 天气小组件、景深前景、切换与开屏动画。全天候显示（AOD）已按需求移除，
// 不再拦截背光，不再有常亮界面。
//
// SBFLockScreenDateView 是锁屏时钟/日期容器，布局变化时通知呈现层重新对齐与扫描。

%hook SBFLockScreenDateView

- (void)layoutSubviews {
    %orig;
    [[AWLockScreenPresenter sharedPresenter] noteLockScreenLayout];
}

- (void)didMoveToWindow {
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
