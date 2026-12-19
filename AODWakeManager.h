#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// AODWake 核心状态机：判断何时接管熄屏、显示 AOD 界面、响应双击唤醒。
/// 只在 SpringBoard 进程内使用，所有界面操作都会切回主线程。
@interface AODWakeManager : NSObject

+ (instancetype)sharedManager;

#pragma mark - 供 Logos Hook 调用

/// 是否正处于「插件自己发起的背光调用」中（避免递归接管 / 误判为系统点亮）
- (BOOL)isInsideHijackedCall;
- (void)setInsideHijackedCall:(BOOL)inside;

/// 把系统请求的背光系数修正为实际要传给原实现的系数。
/// 当请求是「熄屏」（factor <= 0.02）且满足 AOD 条件时，返回环境亮度系数并安排进入 AOD；
/// 其他情况原样返回，并顺带记录正常亮度、在需要时结束 AOD。
- (float)adjustedBacklightFactorForRequestedFactor:(float)factor;

/// 系统调用了「完全点亮屏幕」入口（用户按 Home / 电源键、闹钟或通知点亮等）
- (void)noteScreenFullyOn;

/// 外部请求（如设置面板按钮）：若正在 AOD，先轻触唤醒
- (void)wakeFromAODIfNeeded;

/// 是否正处于 AOD 常亮界面
- (BOOL)isAODActive;

/// 屏幕是否处于真正熄灭状态（未进入 AOD，背光为 0）
- (BOOL)isDisplayAsleep;

@end

NS_ASSUME_NONNULL_END
