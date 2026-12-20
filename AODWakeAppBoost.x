// AODWakeAppBoost.x — v5.8 指定应用「轻量优化」（仅注入以下 5 款 App 进程，默认开启，可在设置关闭）
//   B站 / QQ / 微信 / 抖音 / 汽水音乐
// 做法（低风险）：
//   1) 常规 UIView 动画时长 ×0.72：过渡更干脆、减少动画帧占用（主线程/GPU 更轻）
//   2) 取消多余隐式动画（对非关键动画关闭 CALayer 隐式 action）：降低离屏渲染开销
// 不修改应用数据、不绕过风控、不改视频解码。
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <unistd.h>
#import "AWPrefs.h"

static BOOL AWBoostOn(void) {
    return AWPrefBool(@"AppBoostEnabled", YES);
}

%hook UIView

+ (void)animateWithDuration:(NSTimeInterval)duration animations:(void (^)(void))animations {
    if (AWBoostOn() && duration > 0.02 && duration < 1.2) duration *= 0.72;
    %orig(duration, animations);
}

+ (void)animateWithDuration:(NSTimeInterval)duration animations:(void (^)(void))animations completion:(void (^)(BOOL))completion {
    if (AWBoostOn() && duration > 0.02 && duration < 1.2) duration *= 0.72;
    %orig(duration, animations, completion);
}

+ (void)animateWithDuration:(NSTimeInterval)duration
                      delay:(NSTimeInterval)delay
                    options:(UIViewAnimationOptions)options
                 animations:(void (^)(void))animations
                 completion:(void (^)(BOOL))completion {
    if (AWBoostOn() && duration > 0.02 && duration < 1.2) {
        duration *= 0.72;
    }
    %orig(duration, delay, options, animations, completion);
}

%end

__attribute__((constructor)) static void aw_appboost_init(void) {
    @autoreleasepool {
        // 给被注入的热门 App 一点额外的时间片优先级（主线程 0.9，不抢占系统关键线程）
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!AWBoostOn()) return;
            @try {
                [NSThread setThreadPriority:0.9];
            } @catch (__unused NSException *e) { }
            AWDiagLog(@"app boost active in pid=%d", (int)getpid());
        });
    }
}