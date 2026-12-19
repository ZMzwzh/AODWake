// AWLockContentView.h — 可复用的锁屏内容视图：壁纸 / 压暗 / 粗体大时钟 / 农历日期行 / 小组件 / 景深 / AOD / 开屏动画
#import <UIKit/UIKit.h>
#import "AWTheme.h"

@interface AWLockContentView : UIView

@property (nonatomic, strong, readonly) AWTheme *theme;
/// 常亮显示模式（仿 iPhone 14 Pro 全天候显示）：保留压暗的壁纸、时钟、日期与小组件，整体降低亮度
@property (nonatomic, assign) BOOL aodMode;
/// AOD 防烧屏像素位移
@property (nonatomic, assign) CGPoint burnInOffset;
/// 系统原生时钟中心在自身坐标中的 Y；<=1 时使用默认比例位置
@property (nonatomic, assign) CGFloat anchorY;

- (instancetype)initWithFrame:(CGRect)frame;

- (void)applyTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage animated:(BOOL)animated;
- (void)applyThemeStyle:(AWTheme *)theme animated:(BOOL)animated;
- (void)transitionToTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage duration:(NSTimeInterval)duration;

/// 开屏过渡动画：黑幕淡出 + 时钟从 AOD 的位置/尺寸滑到锁屏位置并变成粗体大字 + 日期与小组件渐显
- (void)playWakeTransition;

- (void)setTimeText:(NSString *)time dateText:(NSString *)date dateHidden:(BOOL)dateHidden;
- (void)setBatteryPercent:(NSInteger)percent charging:(BOOL)charging;
- (void)setCalendarText:(NSString *)text;
- (void)setWeatherText:(NSString *)text;
- (void)setWidgetVisibilityBattery:(BOOL)battery calendar:(BOOL)calendar weather:(BOOL)weather;
- (void)setHintText:(NSString *)text visible:(BOOL)visible;
@end
