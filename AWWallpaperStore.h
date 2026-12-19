// AWWallpaperStore.h — 多壁纸存储（列表 / 当前选中 / 图片文件 / 迁移旧 WallX）
#import <UIKit/UIKit.h>
#import "AWTheme.h"

@interface AWWallpaperStore : NSObject
+ (instancetype)sharedStore;

- (NSInteger)count;
- (NSInteger)currentIndex;
- (NSArray *)themes;                 // AWTheme 数组
- (AWTheme *)themeAtIndex:(NSInteger)index;
- (AWTheme *)currentTheme;           // 没有壁纸时返回 nil（锁屏恢复系统原生外观）
- (NSInteger)revision;               // 任何变更都会 +1，供呈现层判断是否需要重新应用

- (void)selectIndex:(NSInteger)index;
- (void)addWallpaperWithImage:(UIImage *)image completion:(void (^)(NSInteger newIndex))completion;
- (BOOL)removeIndex:(NSInteger)index;
- (void)noteThemeEdited;             // 编辑当前主题后调用：revision+1 并标记待保存
- (void)saveNow;

- (UIImage *)fullImageForTheme:(AWTheme *)theme;
- (UIImage *)thumbImageForTheme:(AWTheme *)theme;
- (UIImage *)depthImageForTheme:(AWTheme *)theme;
- (UIImage *)depthThumbForTheme:(AWTheme *)theme;

+ (NSString *)wallsDirectory;
+ (NSString *)pathForFile:(NSString *)file;
@end
