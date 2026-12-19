// AWWeChatPad.x — 仅微信进程：按需伪装 iPad 形态（userInterfaceIdiom = Pad，Size Class = Regular）
// 注意：微信对非官方 iPad 登录有风控，可能封号；默认关闭，开启即表示自担风险。
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "AWPrefs.h"

static BOOL AWWeChatPadEnabled(void) {
    return AWPrefBool(@"WeChatPadMode", NO);
}

%hook UIDevice

- (UIUserInterfaceIdiom)userInterfaceIdiom {
    if (AWWeChatPadEnabled()) return UIUserInterfaceIdiomPad;
    return %orig;
}

%end

%hook UITraitCollection

- (UIUserInterfaceSizeClass)horizontalSizeClass {
    if (AWWeChatPadEnabled()) return UIUserInterfaceSizeClassRegular;
    return %orig;
}

- (UIUserInterfaceSizeClass)verticalSizeClass {
    if (AWWeChatPadEnabled()) return UIUserInterfaceSizeClassRegular;
    return %orig;
}

%end