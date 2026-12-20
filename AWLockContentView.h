// AWLockContentView.h — 锁屏内容视图：壁纸 / 压暗 / 自动字号粗体大时钟 / 农历日期行 / 小组件 / 景深 / 开屏动画
#import <UIKit/UIKit.h>
#import "AWTheme.h"

@interface AWLockContentView : UIView

@property (nonatomic, strong, readonly) AWTheme *theme;
/// 系统原生时钟中心在自身坐标中的 Y；<=1 时使用默认比例位置（0.205 倍高度）
@property (nonatomic, assign) CGFloat anchorY;

- (instancetype)initWithFrame:(CGRect)frame;

- (void)applyTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage animated:(BOOL)animated;
- (void)applyThemeStyle:(AWTheme *)theme animated:(BOOL)animated;
- (void)transitionToTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage duration:(NSTimeInterval)duration;

/// 开屏过渡动画：黑幕淡出 + 时钟滑上来并放大 + 日期与小组件渐显
- (void)playWakeTransition;

/// v5.8：顶部“灵动岛”胶囊锁标（锁屏出现时胶囊由短变长 + 锁图标弹入；解锁时锁梁打开 + 胶囊拉长淡出）
- (void)playLockBadgeAppear;
- (void)playLockBadgeUnlock;
- (void)resetLockBadge;

- (void)setTimeText:(NSString *)time dateText:(NSString *)date dateHidden:(BOOL)dateHidden;
- (void)setBatteryPercent:(NSInteger)percent charging:(BOOL)charging;
- (void)setCalendarText:(NSString *)text;
- (void)setWeatherText:(NSString *)text;
- (void)setWidgetVisibilityBattery:(BOOL)battery calendar:(BOOL)calendar weather:(BOOL)weather;
@end
