// AWWeather.h — 锁屏天气小组件（ipwho.is 定位 + open-meteo 当前气温，无 key，失败自动隐藏）
#import <UIKit/UIKit.h>

extern NSString *const AWWeatherDidUpdateNotification;

@interface AWWeather : NSObject
+ (instancetype)sharedWeather;
/// 主线程调用：超过 30 分钟或从未获取时发起一次异步刷新（失败有 2 分钟退避）
- (void)refreshIfNeeded;
/// 例如 @"☀ 12°"；没有可用数据时返回 nil
- (NSString *)widgetText;
@end
