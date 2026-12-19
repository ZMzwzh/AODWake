// AWImageUtil.h — 图片解码 / 缩放 / 人脸检测 / 景深前景生成
#import <UIKit/UIKit.h>

/// 用 ImageIO 按最大边长解码（带缓存，自动处理 EXIF 方向）
UIImage *AWDecodeImageAtPath(NSString *path, CGFloat maxPixelSize);

/// 把图片绘制到指定尺寸（cropToFill=YES 时等比铺满并居中裁剪，NO 时等比适配）
UIImage *AWScaleImageToSize(UIImage *image, CGSize targetSize, BOOL cropToFill);

/// 壁纸裁切：等比铺满 750x1334 并居中裁剪
UIImage *AWCroppedWallpaper(UIImage *image, CGSize targetSize);

/// 人脸检测，返回按面积从大到小排序的 NSValue(CGRect)（UIKit 左上角原点的像素坐标）
NSArray *AWDetectFacesInImage(UIImage *image);

/// 用“人脸椭圆羽化”的方式生成前景层（透明 PNG 用），近似 iOS 16 景深
UIImage *AWCreateDepthForeground(UIImage *image, CGRect faceRect);

/// JPEG 编码
NSData *AWJPEGData(UIImage *image, CGFloat quality);
