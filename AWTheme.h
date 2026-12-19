// AWTheme.h — 单个锁屏壁纸的个性化模型（字体 / 颜色 / 大小 / 位置 / 日期 / 压暗 / 景深）
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface AWTheme : NSObject <NSCopying>
@property (nonatomic, copy) NSString *identifier;      // 唯一 id，同时作为派生文件名前缀
@property (nonatomic, copy) NSString *file;            // walls/ 下的主图文件名
@property (nonatomic, copy) NSString *fontName;        // PostScript 字体名
@property (nonatomic, copy) NSString *colorHex;        // #RRGGBB
@property (nonatomic, assign) CGFloat scale;           // 时钟大小倍率 0.70 ~ 1.35
@property (nonatomic, assign) CGFloat offsetY;         // 时钟垂直偏移 -90 ~ 90（以 375 宽度为基准）
@property (nonatomic, assign) CGFloat dim;             // 壁纸压暗 0 ~ 0.7
@property (nonatomic, assign) NSInteger dateStyle;     // 0 日期+星期, 1 仅日期, 2 隐藏
@property (nonatomic, assign) BOOL depth;              // 是否开启景深
@property (nonatomic, assign) BOOL depthAvailable;     // 是否检测到可用的景深人像
@property (nonatomic, assign) NSInteger styleVersion;  // 样式版本：2 = iOS 16 粗体大时钟 + 农历日期行
@property (nonatomic, assign) NSInteger createdAt;     // unix 时间戳

+ (instancetype)themeWithDefaults;
+ (instancetype)themeWithDictionary:(NSDictionary *)dict;
- (NSDictionary *)dictionaryRepresentation;

- (UIColor *)color;
- (UIFont *)clockFontForScale:(CGFloat)layoutScale;
- (NSString *)fontTitle;

+ (NSArray *)fontChoices;      // @[ @{@"name":..., @"title":...}, ... ]
+ (NSArray *)colorChoices;     // @[ @{@"hex":..., @"title":...}, ... ]
+ (NSString *)titleForFont:(NSString *)fontName;
@end
