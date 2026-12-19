// AWEditorSheetView.h — iOS 16 风格「自定锁屏」底部面板：字体 / 颜色 / 大小 / 位置 / 压暗 / 日期 / 小组件 / 景深
#import <UIKit/UIKit.h>
#import "AWTheme.h"

@protocol AWEditorSheetDelegate <NSObject>
- (void)editorSheetThemeChanged:(AWTheme *)theme animated:(BOOL)animated;
- (void)editorSheetWidgetsChanged;
- (void)editorSheetDidTapDone;
@end

@interface AWEditorSheetView : UIView
@property (nonatomic, weak) id<AWEditorSheetDelegate> delegate;
+ (CGFloat)preferredHeight;
- (instancetype)initWithTheme:(AWTheme *)theme width:(CGFloat)width;
@end
