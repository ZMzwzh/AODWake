// AWDockStyle.x — 底部 iPad 风格大 Dock：更大的圆角、毛玻璃底、细描边（不改图标数量，兼容性优先）
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import "AWPrefs.h"

static const NSInteger kAWDockBackgroundTag = 8801;

static UIView *AWDockBackgroundView(UIView *dock) {
    if (!dock) return nil;
    UIView *bg = [dock viewWithTag:kAWDockBackgroundTag];
    if (bg) return bg;
    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
    blur.tag = kAWDockBackgroundTag;
    blur.userInteractionEnabled = NO;
    blur.layer.masksToBounds = YES;
    blur.layer.borderWidth = 0.8;
    blur.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.16].CGColor;
    [dock insertSubview:blur atIndex:0];
    return blur;
}

static void AWDockApplyStyle(UIView *dock) {
    if (!dock) return;
    BOOL enabled = AWPrefBool(@"DockStyleEnabled", YES);

    // 系统自带的 Dock 背景（类名通常含 Background）开启时隐藏，关闭时恢复
    for (UIView *v in dock.subviews) {
        if (v.tag == kAWDockBackgroundTag) continue;
        if ([NSStringFromClass([v class]) rangeOfString:@"Background"].location != NSNotFound) {
            v.alpha = enabled ? 0.0 : 1.0;
        }
    }

    UIView *bg = [dock viewWithTag:kAWDockBackgroundTag];
    if (!enabled) {
        if (bg) bg.hidden = YES;
        return;
    }

    bg = AWDockBackgroundView(dock);
    bg.hidden = NO;

    CGRect b = dock.bounds;
    CGFloat insetX = 8.0;
    CGFloat insetY = 4.0;
    CGRect frame = CGRectMake(insetX, insetY, b.size.width - insetX * 2.0, b.size.height - insetY * 2.0);
    if (frame.size.width < 40.0 || frame.size.height < 20.0) return;
    bg.frame = frame;
    bg.layer.cornerRadius = MIN(30.0, frame.size.height * 0.5);
}

%hook SBDockView

- (void)layoutSubviews {
    %orig;
    AWDockApplyStyle(self);
}

- (void)didMoveToWindow {
    %orig;
    AWDockApplyStyle(self);
}

%end