// AWHomeWallpaper.x — v5.4 桌面壁纸同步
// 把图库里当前选中的壁纸铺到主屏幕图标后面（插在主屏根视图最底层的壁纸/图标列表之间）。
// 纯叠加视图：不改系统壁纸数据库，不改 Dock/图标布局，关闭开关或安全启动时隐藏。
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "AWPrefs.h"
#import "AWWallpaperStore.h"
#import "AWTheme.h"

static const NSInteger kAWHomeWallpaperTag = 8821;
static char kAWHomeWallpaperRevKey;
static BOOL sAWHomeWallLogged = NO;

static BOOL AWHomeWallpaperOn(void) {
    // v5.5：改为实验开关，默认关闭（疑似改动主屏视图层级后影响 Dock / 文件夹背景与动画）
    return !AWSafeBootActive() && AWPrefBool(@"HomeWallpaperEnabled", NO);
}

static UIView *AWHomeWallpaperRoot(UIView *from) {
    UIView *root = from;
    int guard = 0;
    while (root.superview && ![root.superview isKindOfClass:[UIWindow class]] && guard < 30) {
        root = root.superview;
        guard++;
    }
    return root;
}

static void AWHomeWallpaperApply(UIView *scrollView) {
    if (!scrollView) return;
    UIView *root = AWHomeWallpaperRoot(scrollView);
    if (!root) return;

    UIImageView *iv = (UIImageView *)[root viewWithTag:kAWHomeWallpaperTag];
    if (!AWHomeWallpaperOn()) {
        if (iv) iv.hidden = YES;
        return;
    }
    CGRect b = root.bounds;
    if (b.size.width < 40.0 || b.size.height < 40.0) return;

    if (!iv) {
        iv = [[UIImageView alloc] initWithFrame:b];
        iv.tag = kAWHomeWallpaperTag;
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.clipsToBounds = YES;
        iv.userInteractionEnabled = NO;
        iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        // 插到所有“壁纸类”子视图之后、图标列表之前
        NSInteger idx = 0;
        NSArray *subs = root.subviews;
        for (NSUInteger i = 0; i < subs.count; i++) {
            NSString *cn = NSStringFromClass([[subs objectAtIndex:i] class]);
            if ([cn rangeOfString:@"Wallpaper"].location != NSNotFound) idx = (NSInteger)i + 1;
        }
        if (idx > (NSInteger)subs.count) idx = (NSInteger)subs.count;
        [root insertSubview:iv atIndex:idx];
        if (!sAWHomeWallLogged) {
            sAWHomeWallLogged = YES;
            AWDiagLog(@"home wallpaper inserted root=%@ z=%ld", NSStringFromClass([root class]), (long)idx);
        }
    }
    if (!CGRectEqualToRect(iv.frame, b)) iv.frame = b;

    AWWallpaperStore *store = [AWWallpaperStore sharedStore];
    NSInteger rev = [store revision];
    NSNumber *lastRev = objc_getAssociatedObject(iv, &kAWHomeWallpaperRevKey);
    UIImage *img = nil;
    AWTheme *theme = [store currentTheme];
    if (theme && theme.file.length > 0) img = [store fullImageForTheme:theme];
    if (!lastRev || [lastRev integerValue] != rev || iv.image != img) {
        objc_setAssociatedObject(iv, &kAWHomeWallpaperRevKey, @(rev), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        iv.image = img;
    }
    iv.hidden = (img == nil);
}

%hook SBIconScrollView

- (void)didMoveToWindow {
    %orig;
    AWHomeWallpaperApply((UIView *)self);
}

- (void)layoutSubviews {
    %orig;
    AWHomeWallpaperApply((UIView *)self);
}

%end