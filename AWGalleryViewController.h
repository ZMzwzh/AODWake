// AWGalleryViewController.h — iOS 16 风格壁纸图库：横向卡片、切换动画、新增/删除、自定锁屏面板
#import <UIKit/UIKit.h>

@interface AWGalleryViewController : UIViewController
+ (BOOL)isPresented;
+ (void)presentGallery;
+ (void)dismissGalleryAnimated:(BOOL)animated;
@end
