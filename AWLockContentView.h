// AWLockContentView.h — 可复用的锁屏内容视图：壁纸 / 压暗 / 时钟 / 日期 / 小组件 / 景深前景 / AOD 模式
#import <UIKit/UIKit.h>
#import "AWTheme.h"

@interface AWLockContentView : UIView

@property (nonatomic, strong, readonly) AWTheme *theme;
/// 常亮显示模式：纯黑背景、隐藏壁纸与景深、只保留时钟/日期/电量与底部提示
@property (nonatomic, assign) BOOL aodMode;
/// AOD 防烧屏像素位移
@property (nonatomic, assign) CGPoint burnInOffset;
/// 系统原生时钟中心在自身坐标中的 Y；<=1 时使用默认比例位置
@property (nonatomic, assign) CGFloat anchorY;

- (instancetype)initWithFrame:(CGRect)frame;

- (void)applyTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage animated:(BOOL)animated;
- (void)applyThemeStyle:(AWTheme *)theme animated:(BOOL)animated;
- (void)transitionToTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage duration:(NSTimeInterval)duration;

- (void)setTimeText:(NSString *)time dateText:(NSString *)date dateHidden:(BOOL)dateHidden;
- (void)setBatteryPercent:(NSInteger)percent charging:(BOOL)charging;
- (void)setCalendarText:(NSString *)text;
- (void)setWeatherText:(NSString *)text;
- (void)setWidgetVisibilityBattery:(BOOL)battery calendar:(BOOL)calendar weather:(BOOL)weather;
- (void)setHintText:(NSString *)text visible:(BOOL)visible;
@end
