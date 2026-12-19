// AWSettingsSheetView.h — 锁屏壁纸图库内的「设置」面板：无需 PreferenceLoader 也能改全部开关 / 修复 App Store / 注销
#import <UIKit/UIKit.h>

@protocol AWSettingsSheetDelegate <NSObject>
- (void)settingsSheetDidChange;
- (void)settingsSheetDidTapRepairStore;
- (void)settingsSheetDidTapLoginFix;
- (void)settingsSheetDidTapRespring;
- (void)settingsSheetDidTapDone;
@end

@interface AWSettingsSheetView : UIView
@property (nonatomic, weak) id<AWSettingsSheetDelegate> delegate;
+ (CGFloat)preferredHeight;
- (instancetype)initWithWidth:(CGFloat)width;
@end
