// AWLockScreenPresenter.h — 把自定义壁纸/时钟/小组件挂到 iOS 12 锁屏上，并响应长按手势
#import <UIKit/UIKit.h>

@interface AWLockScreenPresenter : NSObject <UIGestureRecognizerDelegate>

+ (instancetype)sharedPresenter;

/// 在主线程调用一次：启动 0.5s 轻量定时器（只做状态比较，不遍历视图树）
- (void)start;

/// 锁屏布局变化时由 Tweak 调用（标记需要重新扫描一次时钟/日期视图）
- (void)noteLockScreenLayout;

/// 主题 / 壁纸切换后由图库调用（带动画刷新锁屏内容）
- (void)refreshFromStoreAnimated:(BOOL)animated;

/// 小组件显示开关变化后调用
- (void)refreshWidgets;

/// 设置面板「打开壁纸图库」按钮触发（Darwin 通知 com.qwenwork.aodwake.opengallery）
- (void)handleOpenGalleryRequest;

- (BOOL)isOverlayShowing;

/// v5.11：锁屏控制器即将消失（解锁开始）/ 即将出现（锁屏出现）—— 立即隐藏 / 重新允许显示
- (void)noteLockScreenWillDisappear;
- (void)noteLockScreenWillAppear;
@end
