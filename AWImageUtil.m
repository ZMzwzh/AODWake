#import "AWImageUtil.h"
#import <ImageIO/ImageIO.h>
#import <CoreImage/CoreImage.h>
#import <CoreGraphics/CoreGraphics.h>

static NSCache *AWImageCache(void) {
    static NSCache *cache = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cache = [[NSCache alloc] init];
        cache.countLimit = 24;
        cache.totalCostLimit = 56 * 1024 * 1024;
    });
    return cache;
}

UIImage *AWDecodeImageAtPath(NSString *path, CGFloat maxPixelSize) {
    if (![path isKindOfClass:[NSString class]] || path.length == 0) return nil;
    if (maxPixelSize < 16.0) maxPixelSize = 16.0;
    NSString *key = [NSString stringWithFormat:@"%@|%.0f", path, maxPixelSize];
    NSCache *cache = AWImageCache();
    UIImage *cached = [cache objectForKey:key];
    if (cached) return cached;

    NSURL *url = [NSURL fileURLWithPath:path];
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
    if (!src) return nil;
    NSDictionary *opts = @{
        (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize: @(maxPixelSize),
        (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (__bridge NSString *)kCGImageSourceShouldCacheImmediately: @YES,
    };
    CGImageRef cg = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)opts);
    CFRelease(src);
    if (!cg) return nil;
    UIImage *result = [UIImage imageWithCGImage:cg scale:1.0 orientation:UIImageOrientationUp];
    CGImageRelease(cg);
    if (result) {
        NSUInteger w = (NSUInteger)(result.size.width * result.scale);
        NSUInteger h = (NSUInteger)(result.size.height * result.scale);
        [cache setObject:result forKey:key cost:w * h * 4];
    }
    return result;
}

UIImage *AWScaleImageToSize(UIImage *image, CGSize targetSize, BOOL cropToFill) {
    if (!image) return nil;
    if (targetSize.width < 1.0 || targetSize.height < 1.0) return nil;
    CGSize src = image.size;
    if (src.width < 1.0 || src.height < 1.0) return nil;

    UIGraphicsBeginImageContextWithOptions(targetSize, YES, 1.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (ctx) {
        [[UIColor blackColor] setFill];
        UIRectFill(CGRectMake(0, 0, targetSize.width, targetSize.height));
    }
    CGRect dst;
    if (cropToFill) {
        CGFloat s = MAX(targetSize.width / src.width, targetSize.height / src.height);
        CGFloat dw = src.width * s;
        CGFloat dh = src.height * s;
        dst = CGRectMake((targetSize.width - dw) * 0.5, (targetSize.height - dh) * 0.5, dw, dh);
    } else {
        CGFloat s = MIN(targetSize.width / src.width, targetSize.height / src.height);
        CGFloat dw = src.width * s;
        CGFloat dh = src.height * s;
        dst = CGRectMake((targetSize.width - dw) * 0.5, (targetSize.height - dh) * 0.5, dw, dh);
    }
    [image drawInRect:dst];
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return out;
}

UIImage *AWCroppedWallpaper(UIImage *image, CGSize targetSize) {
    return AWScaleImageToSize(image, targetSize, YES);
}

NSArray *AWDetectFacesInImage(UIImage *image) {
    if (!image || !image.CGImage) return nil;
    NSMutableArray *result = [NSMutableArray array];
    @autoreleasepool {
        CIImage *ci = [CIImage imageWithCGImage:image.CGImage];
        if (!ci) return nil;
        NSDictionary *opts = @{ CIDetectorAccuracy: CIDetectorAccuracyLow };
        CIDetector *det = [CIDetector detectorOfType:CIDetectorTypeFace context:nil options:opts];
        if (!det) return nil;
        NSArray *features = [det featuresInImage:ci options:@{ CIDetectorImageOrientation: @1 }];
        CGFloat H = (CGFloat)CGImageGetHeight(image.CGImage);
        CGFloat W = (CGFloat)CGImageGetWidth(image.CGImage);
        for (CIFaceFeature *f in features) {
            CGRect b = f.bounds;   // CIImage 像素坐标，左下角原点
            if (b.size.width < 4.0 || b.size.height < 4.0) continue;
            CGFloat topY = H - (b.origin.y + b.size.height);
            CGRect r = CGRectMake(b.origin.x, topY, b.size.width, b.size.height);
            // 限制在图片范围内
            r = CGRectIntersection(r, CGRectMake(0, 0, W, H));
            if (r.size.width < 4.0 || r.size.height < 4.0) continue;
            [result addObject:[NSValue valueWithCGRect:r]];
        }
        [result sortUsingComparator:^NSComparisonResult(id a, id b) {
            CGRect ra = [a CGRectValue];
            CGRect rb = [b CGRectValue];
            CGFloat aa = ra.size.width * ra.size.height;
            CGFloat ab = rb.size.width * rb.size.height;
            if (aa > ab) return NSOrderedAscending;
            if (aa < ab) return NSOrderedDescending;
            return NSOrderedSame;
        }];
    }
    return result;
}

UIImage *AWCreateDepthForeground(UIImage *image, CGRect faceRect) {
    if (!image) return nil;
    CGFloat W = image.size.width;
    CGFloat H = image.size.height;
    if (W < 4.0 || H < 4.0) return nil;

    // 主体椭圆：以人脸为中心并向下延伸（包含颈部与部分肩部）
    CGFloat cx = CGRectGetMidX(faceRect);
    CGFloat cy = CGRectGetMidY(faceRect) + faceRect.size.height * 0.42;
    CGFloat rx = faceRect.size.width * 1.50;
    CGFloat ry = faceRect.size.height * 1.85;
    if (rx < 12.0) rx = 12.0;
    if (ry < 12.0) ry = 12.0;

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(W, H), NO, 1.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) {
        UIGraphicsEndImageContext();
        return nil;
    }
    [image drawInRect:CGRectMake(0, 0, W, H)];

    // 用径向渐变 DestinationIn 做椭圆羽化：中心不透明，边缘渐隐
    CGContextSaveGState(ctx);
    CGContextSetBlendMode(ctx, kCGBlendModeDestinationIn);
    CGContextTranslateCTM(ctx, cx, cy);
    CGContextScaleCTM(ctx, rx, ry);
    CGFloat comps[8] = { 1.0, 1.0, 1.0, 1.0,   1.0, 1.0, 1.0, 0.0 };
    CGFloat locs[2] = { 0.60, 1.0 };
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGGradientRef grad = CGGradientCreateWithColorComponents(space, comps, locs, 2);
    if (grad) {
        CGContextDrawRadialGradient(ctx, grad, CGPointZero, 0.0, CGPointZero, 1.0, kCGGradientDrawsAfterEndLocation);
        CGGradientRelease(grad);
    }
    CGColorSpaceRelease(space);
    CGContextRestoreGState(ctx);

    UIImage *fg = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return fg;
}

NSData *AWJPEGData(UIImage *image, CGFloat quality) {
    if (!image) return nil;
    if (quality < 0.0) quality = 0.0;
    if (quality > 1.0) quality = 1.0;
    return UIImageJPEGRepresentation(image, quality);
}
