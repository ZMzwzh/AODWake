// AWStatusBar.x — v5.1 状态栏图标重绘（仅 SpringBoard 进程）
// · 电池：iOS 16 风格圆角电池 + 数字百分比直接画在电池内部（充电绿、低电量红、低电量模式黄）
// · 信号：iOS 16 风格圆角四格信号条（数据取自系统信号格数，取不到就保留原生，不冒险）
// · Wi-Fi：iOS 12 原生 WiFi 图标本身已是圆弧风格，与 iOS 16 接近，未重绘（避免误判私有类）
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "AWPrefs.h"

static BOOL AWStatusBarStyleOn(void) {
    // v5.7：按需求改为默认开启（电池内显百分比的 iOS 16 风格外观）；安全启动时自动跳过
    return !AWSafeBootActive() && AWPrefBool(@"StatusBarStyleEnabled", YES);
}

static BOOL sAWSBLogged = NO;

static __weak UIView *gAWBatteryItem = nil;
static __weak UIView *gAWSignalItem = nil;

#pragma mark - 电池视图

@interface AWBatteryBadgeView : UIView
@property (nonatomic, assign) CGFloat level;      // 0..1
@property (nonatomic, assign) BOOL charging;
@property (nonatomic, assign) BOOL lowPower;
@property (nonatomic, strong) UIColor *fgColor;
@end

@implementation AWBatteryBadgeView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)setLevel:(CGFloat)level {
    if (fabs(_level - level) < 0.001) return;
    _level = level;
    [self setNeedsDisplay];
}

- (void)setCharging:(BOOL)charging {
    if (_charging == charging) return;
    _charging = charging;
    [self setNeedsDisplay];
}

- (void)setLowPower:(BOOL)lowPower {
    if (_lowPower == lowPower) return;
    _lowPower = lowPower;
    [self setNeedsDisplay];
}

- (void)setFgColor:(UIColor *)fgColor {
    if (_fgColor == fgColor) return;
    _fgColor = fgColor;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 8.0 || h < 6.0) return;

    CGFloat capW = 1.7;
    CGFloat bodyW = w - capW - 0.6;
    CGFloat bodyH = MIN(h - 1.4, bodyW * 0.50);
    if (bodyH < 6.0) bodyH = MAX(6.0, h - 0.8);
    CGFloat bodyX = 0.3;
    CGFloat bodyY = (h - bodyH) / 2.0;
    if (bodyY < 0.0) bodyY = 0.0;

    UIColor *fg = self.fgColor ?: [UIColor whiteColor];
    CGRect body = CGRectMake(bodyX, bodyY, bodyW, bodyH);
    CGFloat radius = bodyH * 0.34;

    // 电池外框
    UIBezierPath *outline = [UIBezierPath bezierPathWithRoundedRect:body cornerRadius:radius];
    outline.lineWidth = 1.15;
    [fg setStroke];
    [outline stroke];

    // 正极（右侧小凸起）
    CGRect nubRect = CGRectMake(bodyX + bodyW + 0.25, bodyY + bodyH * 0.30, capW, bodyH * 0.40);
    UIBezierPath *nub = [UIBezierPath bezierPathWithRoundedRect:nubRect cornerRadius:capW * 0.5];
    [fg setFill];
    [nub fill];

    // 电量填充
    CGFloat inset = 1.75;
    CGFloat innerW = bodyW - inset * 2.0;
    CGFloat innerH = bodyH - inset * 2.0;
    CGFloat lvl = MAX(0.0, MIN(1.0, self.level));
    if (innerW > 1.0 && innerH > 1.0 && lvl > 0.01) {
        CGFloat fw = innerW * lvl;
        if (fw < innerH) fw = MIN(innerH, innerW);   // 少电量也保留一个小圆角块，保持可读
        if (fw > innerW) fw = innerW;
        UIColor *fill = fg;
        if (self.charging) {
            fill = [UIColor colorWithRed:0.19 green:0.81 blue:0.35 alpha:1.0];
        } else if (self.lowPower) {
            fill = [UIColor colorWithRed:1.0 green:0.80 blue:0.0 alpha:1.0];
        } else if (lvl <= 0.20) {
            fill = [UIColor colorWithRed:1.0 green:0.27 blue:0.23 alpha:1.0];
        }
        CGRect fr = CGRectMake(bodyX + inset, bodyY + inset, fw, innerH);
        UIBezierPath *fp = [UIBezierPath bezierPathWithRoundedRect:fr cornerRadius:innerH * 0.34];
        [fill setFill];
        [fp fill];
    }

    // 电池内百分比数字：从大变到小直到塞进电池内
    NSString *txt = [NSString stringWithFormat:@"%ld", (long)lround(lvl * 100.0)];
    CGFloat availW = bodyW - 2.4;
    UIFont *font = nil;
    for (CGFloat size = 11.0; size >= 6.0; size -= 0.5) {
        UIFont *f = [UIFont systemFontOfSize:size weight:UIFontWeightBold];
        CGSize ts = [txt sizeWithAttributes:@{ NSFontAttributeName: f }];
        if (ts.width <= availW) {
            font = f;
            break;
        }
    }
    if (!font) font = [UIFont systemFontOfSize:6.0 weight:UIFontWeightBold];
    NSDictionary *attrs = @{ NSFontAttributeName: font, NSForegroundColorAttributeName: fg };
    CGSize ts = [txt sizeWithAttributes:attrs];
    CGPoint pt = CGPointMake(bodyX + (bodyW - ts.width) / 2.0, bodyY + (bodyH - ts.height) / 2.0 - 0.2);
    [txt drawAtPoint:pt withAttributes:attrs];
}

@end

#pragma mark - 信号条视图

@interface AWSignalBarsView : UIView
@property (nonatomic, assign) int bars;   // 0..5
@property (nonatomic, strong) UIColor *fgColor;
@end

@implementation AWSignalBarsView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)setBars:(int)bars {
    if (_bars == bars) return;
    _bars = bars;
    [self setNeedsDisplay];
}

- (void)setFgColor:(UIColor *)fgColor {
    if (_fgColor == fgColor) return;
    _fgColor = fgColor;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 8.0 || h < 6.0) return;
    UIColor *fg = self.fgColor ?: [UIColor whiteColor];

    int n = 4;
    CGFloat gap = MAX(1.0, w * 0.085);
    CGFloat barW = (w - gap * (n - 1)) / n;
    if (barW < 1.5) return;
    CGFloat topPad = 0.6;
    CGFloat usableH = h - topPad;
    CGFloat ratios[4] = { 0.42, 0.62, 0.82, 1.0 };

    int filled = self.bars;
    if (filled > 5) filled = 5;
    if (filled < 0) filled = 0;
    // 系统信号格数 0..5 → 四格里的点亮数（0→0, 1→1, 2→1, 3→2, 4→3, 5→4）
    int lit = 0;
    if (filled >= 5) lit = 4;
    else if (filled == 4) lit = 3;
    else if (filled == 3) lit = 2;
    else if (filled == 2) lit = 1;
    else if (filled == 1) lit = 1;

    for (int i = 0; i < n; i++) {
        CGFloat bh = usableH * ratios[i];
        if (bh < 2.0) bh = 2.0;
        CGRect r = CGRectMake(i * (barW + gap), h - bh - 0.4, barW, bh);
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:barW * 0.5];
        CGFloat alpha = (i < lit) ? 1.0 : 0.32;
        [[fg colorWithAlphaComponent:alpha] setFill];
        [p fill];
    }
}

@end

#pragma mark - 应用到系统视图

static char kAWBatteryBadgeKey;
static char kAWSignalBadgeKey;
static char kAWOrigHidden2Key;

static UIColor *AWForegroundOfItem(UIView *item) {
    UIColor *fg = nil;
    @try {
        id v = [item valueForKey:@"foregroundColor"];
        if ([v isKindOfClass:[UIColor class]]) fg = v;
    } @catch (__unused NSException *e) { fg = nil; }
    if (!fg) {
        @try {
            id v = [item valueForKey:@"_foregroundColor"];
            if ([v isKindOfClass:[UIColor class]]) fg = v;
        } @catch (__unused NSException *e) { fg = nil; }
    }
    if (!fg) fg = [UIColor whiteColor];
    return fg;
}

static void AWHideNativeChildren(UIView *item, UIView *keep) {
    for (UIView *sv in item.subviews) {
        if (sv == keep) continue;
        if (!sv.hidden) {
            objc_setAssociatedObject(sv, &kAWOrigHidden2Key, @(1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        sv.hidden = YES;
    }
}

static void AWRestoreNativeChildren(UIView *item, UIView *keep) {
    for (UIView *sv in item.subviews) {
        if (sv == keep) continue;
        if (objc_getAssociatedObject(sv, &kAWOrigHidden2Key)) {
            sv.hidden = NO;
            objc_setAssociatedObject(sv, &kAWOrigHidden2Key, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}

static void AWBatteryApply(UIView *item) {
    if (!item) return;
    AWBatteryBadgeView *badge = objc_getAssociatedObject(item, &kAWBatteryBadgeKey);
    if (!AWStatusBarStyleOn()) {
        // 关闭/安全启动：不创建、不碰系统视图，仅恢复原生
        if (badge) {
            badge.hidden = YES;
            AWRestoreNativeChildren(item, badge);
        }
        return;
    }
    if (!badge) {
        badge = [[AWBatteryBadgeView alloc] initWithFrame:item.bounds];
        badge.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(item, &kAWBatteryBadgeKey, badge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [item addSubview:badge];
    }
    if (item.bounds.size.width < 12.0 || item.bounds.size.height < 6.0) {
        badge.hidden = YES;
        AWRestoreNativeChildren(item, badge);
        return;
    }
    if (!sAWSBLogged) {
        sAWSBLogged = YES;
        AWDiagLog(@"statusbar battery style on: item=%@ bounds=%@", NSStringFromClass([item class]), NSStringFromCGRect(item.bounds));
    }
    badge.hidden = NO;
    if (!CGRectEqualToRect(badge.frame, item.bounds)) badge.frame = item.bounds;
    AWHideNativeChildren(item, badge);

    badge.fgColor = AWForegroundOfItem(item);
    AWEnsureBatteryMonitoring();
    float lvl = AWBatteryLevel();
    badge.level = (lvl < 0.0f) ? 0.0 : (CGFloat)lvl;
    badge.charging = AWIsCharging();
    BOOL lowPower = NO;
    @try { lowPower = [NSProcessInfo processInfo].lowPowerModeEnabled; } @catch (__unused NSException *e) { lowPower = NO; }
    badge.lowPower = lowPower;
    [badge setNeedsDisplay];
}

/// 取系统信号格数（0..5）；取不到返回 -1（此时保留原生图标）
static int AWSignalBarsOfItem(UIView *item) {
    @try {
        id v = [item valueForKey:@"signalStrengthBars"];
        if ([v isKindOfClass:[NSNumber class]]) {
            int b = [v intValue];
            if (b >= 0 && b <= 5) return b;
        }
    } @catch (__unused NSException *e) { }
    @try {
        Class agg = objc_getClass("SBStatusBarStateAggregator");
        if (agg) {
            id inst = nil;
            if ([agg respondsToSelector:@selector(sharedInstance)]) {
                inst = ((id (*)(id, SEL))objc_msgSend)(agg, sel_registerName("sharedInstance"));
            }
            if (inst && [inst respondsToSelector:sel_registerName("signalStrengthBars")]) {
                int b = ((int (*)(id, SEL))objc_msgSend)(inst, sel_registerName("signalStrengthBars"));
                if (b >= 0 && b <= 5) return b;
            }
        }
    } @catch (__unused NSException *e) { }
    return -1;
}

static void AWSignalApply(UIView *item) {
    if (!item) return;
    AWSignalBarsView *badge = objc_getAssociatedObject(item, &kAWSignalBadgeKey);
    if (!AWStatusBarStyleOn()) {
        if (badge) {
            badge.hidden = YES;
            AWRestoreNativeChildren(item, badge);
        }
        return;
    }
    if (!badge) {
        badge = [[AWSignalBarsView alloc] initWithFrame:item.bounds];
        badge.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(item, &kAWSignalBadgeKey, badge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [item addSubview:badge];
    }
    int bars = AWSignalBarsOfItem(item);
    if (bars < 0 || item.bounds.size.width < 10.0 || item.bounds.size.height < 6.0) {
        badge.hidden = YES;
        AWRestoreNativeChildren(item, badge);
        return;
    }
    badge.hidden = NO;
    if (!CGRectEqualToRect(badge.frame, item.bounds)) badge.frame = item.bounds;
    AWHideNativeChildren(item, badge);
    badge.fgColor = AWForegroundOfItem(item);
    badge.bars = bars;
    [badge setNeedsDisplay];
}

#pragma mark - Hook

%hook UIStatusBarBatteryItemView

- (void)layoutSubviews {
    %orig;
    gAWBatteryItem = self;
    AWBatteryApply(self);
}

- (void)didMoveToWindow {
    %orig;
    gAWBatteryItem = self;
    AWBatteryApply(self);
}

// 屏蔽原生电池绘制（背景图/填充/百分比），全部改由我们的 badge 视图画
- (void)drawRect:(CGRect)rect {
    if (AWStatusBarStyleOn()) return;
    %orig;
}

%end

%hook UIStatusBarSignalStrengthItemView

- (void)layoutSubviews {
    %orig;
    gAWSignalItem = self;
    AWSignalApply(self);
}

- (void)didMoveToWindow {
    %orig;
    gAWSignalItem = self;
    AWSignalApply(self);
}

- (void)drawRect:(CGRect)rect {
    if (AWStatusBarStyleOn() && AWSignalBarsOfItem(self) >= 0) return;
    %orig;
}

%end

#pragma mark - 定时刷新（电量/信号变化时系统不一定触发 layoutSubviews）

@interface AWStatusBarRefresher : NSObject
+ (instancetype)shared;
- (void)aw_tick;
@end

@implementation AWStatusBarRefresher

+ (instancetype)shared {
    static AWStatusBarRefresher *r = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ r = [[self alloc] init]; });
    return r;
}

- (void)aw_tick {
    if (![NSThread isMainThread]) return;
    UIView *b = gAWBatteryItem;
    UIView *s = gAWSignalItem;
    if (b) AWBatteryApply(b);
    if (s) AWSignalApply(s);
}

@end

__attribute__((constructor)) static void aw_statusbar_init(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSTimer *t = [NSTimer timerWithTimeInterval:2.0
                                             target:[AWStatusBarRefresher shared]
                                           selector:@selector(aw_tick)
                                           userInfo:nil
                                            repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
    });
}