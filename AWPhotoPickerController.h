// AWPhotoPickerController.h — 自带相册选择器（直接读取 /var/mobile/Media/DCIM，无需相册权限弹窗）
#import <UIKit/UIKit.h>

@class AWPhotoPickerController;

@protocol AWPhotoPickerDelegate <NSObject>
- (void)photoPicker:(AWPhotoPickerController *)picker didPickImage:(UIImage *)image;
- (void)photoPickerDidCancel:(AWPhotoPickerController *)picker;
@end

@interface AWPhotoPickerController : UIViewController <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, weak) id<AWPhotoPickerDelegate> delegate;
@end
