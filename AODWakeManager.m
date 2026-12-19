#import "AODWakeManager.h"

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dispatch/dispatch.h>
#import <math.h>

#import "AWPrefs.h"
#import "AWTheme.h"
#import "AWWallpaperStore.h"

// 系统请求的背光系数不大于该值时，视为「准备熄屏 / 已熄屏」
static const float kAWBacklightOffThreshold = 0.02f;

// 进入 AOD 后，忽略「系统点亮」通知的宽限时间（等背光渐暗动画结束）
static const NSTimeInterval kAWEnterGracePeriod = 1.5;
// 进入 AOD 后，开始用 backlightFactor 对账的宽限时间
static const NSTimeInterval kAWReconcileGracePeriod = 3.0;

#pragma mark - 电池图标（纯绘制，无需图片资源）

@interface AODBatteryView : UIView
@property (nonatomic, assign) CGFloat level;   // 0.0 ~ 1.0
@property (nonatomic, assign) BOOL charging;
@end

@implementation AODBatteryView

- (void)setLevel:(CGFloat)level {
    if (_level == level) {
        return;
    }
    _level = level;
    [self setNeedsDisplay];
}

- (void)setCharging:(BOOL)charging {
    if (_charging == charging) {
        return;
    }
    _charging = charging;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (context == NULL) {
        return;
    }
    CGFloat width = rect.size.width;
    CGFloat height = rect.size.height;
    UIColor *strokeColor = [UIColor colorWithWhite:1.0 alpha:0.62];

    // 电池外框
    CGRect body = CGRectMake(1.0, 1.0, width - 5.0, height - 2.0);
    UIBezierPath *outline = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(body, 0.5, 0.5)
                                                          cornerRadius:3.2];
    outline.lineWidth = 1.2;
    [strokeColor setStroke];
    [outline stroke];

    // 电池正极
    UIBezierPath *tip = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(CGRectGetMaxX(body) + 1.2,
                                                                           height * 0.5 - 2.5,
                                                                           2.0, 5.0)
                                                   cornerRadius:1.0];
    [strokeColor setFill];
    [tip fill];

    // 电量填充
    CGFloat inset = 2.6;
    CGFloat maxFillWidth = body.size.width - inset * 2.0;
    CGFloat clampedLevel = MIN(MAX((CGFloat)self.level, 0.0), 1.0);
    CGFloat fillWidth = self.charging ? maxFillWidth : MAX(maxFillWidth * clampedLevel, 2.0);
    CGRect fillRect = CGRectMake(CGRectGetMinX(body) + inset,
                                 CGRectGetMinY(body) + inset,
                                 fillWidth,
                                 body.size.height - inset * 2.0);
    UIBezierPath *fillPath = [UIBezierPath bezierPathWithRoundedRect:fillRect cornerRadius:1.5];
    UIColor *fillColor = self.charging
        ? [UIColor colorWithRed:0.20 green:0.84 blue:0.36 alpha:0.9]
        : [UIColor colorWithWhite:1.0 alpha:0.80];
    [fillColor setFill];
    [fillPath fill];
}

@end

#pragma mark - AOD 界面

@interface AODOverlayView : UIView
@property (nonatomic, strong) UILabel *timeLabel;
@property (nonatomic, strong) UILabel *dateLabel;
@property (nonatomic, strong) UILabel *batteryLabel;
@property (nonatomic, strong) UILabel *hintLabel;
@property (nonatomic, strong) AODBatteryView *batteryView;
- (void)applyShowDate:(BOOL)showDate showBattery:(BOOL)showBattery showHint:(BOOL)showHint;
@end

@implementation AODOverlayView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor blackColor];
        self.opaque = YES;
        self.userInteractionEnabled = YES;
        self.multipleTouchEnabled = NO;

        _timeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _timeLabel.backgroundColor = [UIColor clearColor];
        _timeLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.90];
        _timeLabel.textAlignment = NSTextAlignmentCenter;
        _timeLabel.adjustsFontSizeToFitWidth = YES;
        _timeLabel.minimumScaleFactor = 0.4;
        _timeLabel.baselineAdjustment = UIBaselineAdjustmentAlignCenters;
        UIFont *timeFont = [UIFont fontWithName:@"HelveticaNeue-UltraLight" size:104.0];
        if (timeFont == nil) {
            timeFont = [UIFont systemFontOfSize:104.0 weight:UIFontWeightUltraLight];
        }
        _timeLabel.font = timeFont;
        [self addSubview:_timeLabel];

        _dateLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _dateLabel.backgroundColor = [UIColor clearColor];
        _dateLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.58];
        _dateLabel.textAlignment = NSTextAlignmentCenter;
        _dateLabel.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightRegular];
        [self addSubview:_dateLabel];

        _batteryView = [[AODBatteryView alloc] initWithFrame:CGRectZero];
        _batteryView.backgroundColor = [UIColor clearColor];
        _batteryView.opaque = NO;
        [self addSubview:_batteryView];

        _batteryLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _batteryLabel.backgroundColor = [UIColor clearColor];
        _batteryLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.78];
        _batteryLabel.textAlignment = NSTextAlignmentLeft;
        _batteryLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightRegular];
        [self addSubview:_batteryLabel];

        _hintLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _hintLabel.backgroundColor = [UIColor clearColor];
        _hintLabel.text = @"双击屏幕唤醒";
        _hintLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.34];
        _hintLabel.textAlignment = NSTextAlignmentCenter;
        _hintLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
        [self addSubview:_hintLabel];
    }
    return self;
}

- (void)applyShowDate:(BOOL)showDate showBattery:(BOOL)showBattery showHint:(BOOL)showHint {
    self.dateLabel.hidden = !showDate;
    self.batteryView.hidden = !showBattery;
    self.batteryLabel.hidden = !showBattery;
    self.hintLabel.hidden = !showHint;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];

    CGFloat width = self.bounds.size.width;
    CGFloat height = self.bounds.size.height;

    // 时间：屏幕偏上方约 30% 处，居中
    CGFloat clockCenterY = height * 0.30;
    UIFont *tf = self.timeLabel.font ?: [UIFont systemFontOfSize:104.0];
    CGFloat timeHeight = MAX(120.0, ceil(tf.lineHeight) + 8.0);
    self.timeLabel.frame = CGRectMake(12.0, clockCenterY - timeHeight * 0.5, width - 24.0, timeHeight);

    // 日期：时间正下方
    self.dateLabel.frame = CGRectMake(16.0, clockCenterY + timeHeight * 0.5 - 6.0, width - 32.0, 24.0);

    // 电量：图标 + 百分比，底部居中
    CGFloat groupY = height - 92.0;
    CGFloat iconWidth = 27.0;
    CGFloat iconHeight = 13.0;
    CGFloat gap = 7.0;
    CGFloat percentWidth = 54.0;
    CGFloat totalWidth = iconWidth + gap + percentWidth;
    CGFloat startX = floor((width - totalWidth) * 0.5);
    self.batteryView.frame = CGRectMake(startX, floor(groupY + (24.0 - iconHeight) * 0.5), iconWidth, iconHeight);
    self.batteryLabel.frame = CGRectMake(startX + iconWidth + gap, groupY, percentWidth, 24.0);

    // 提示：最底部
    self.hintLabel.frame = CGRectMake(16.0, height - 48.0, width - 32.0, 18.0);
}

@end

@interface AODOverlayViewController : UIViewController
@end

@implementation AODOverlayViewController

- (void)loadView {
    self.view = [[AODOverlayView alloc] initWithFrame:[UIScreen mainScreen].bounds];
}

- (BOOL)prefersStatusBarHidden {
    return YES;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

- (BOOL)shouldAutorotate {
    return YES;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskAllButUpsideDown;
}

@end

#pragma mark - 管理器

@interface AODWakeManager ()
@property (nonatomic, assign) BOOL hijackedCallInProgress;
@property (nonatomic, assign) BOOL suppressHijack;
@property (nonatomic, assign) BOOL aodActive;
@property (nonatomic, assign) BOOL displayAsleep;
@property (nonatomic, assign) float ambientAtEntry;
@property (nonatomic, assign) NSTimeInterval enteredAt;
@property (nonatomic, assign) float lastUserBrightness;
@property (nonatomic, strong, nullable) UIWindow *overlayWindow;
@property (nonatomic, strong, nullable) NSTimer *tickTimer;
@property (nonatomic, strong) NSDateFormatter *timeFormatter;
@property (nonatomic, strong) NSDateFormatter *dateFormatter;
@property (nonatomic, copy, nullable) NSString *lastTimeText;
@property (nonatomic, copy, nullable) NSString *lastDateText;
@property (nonatomic, assign) NSInteger tickCount;
@property (nonatomic, assign) NSInteger burnPhase;
@property (nonatomic, assign) NSInteger lastBatteryPercent;
@property (nonatomic, assign) BOOL lastCharging;
@end

@implementation AODWakeManager

+ (instancetype)sharedManager {
    static AODWakeManager *manager = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [[self alloc] init];
    });
    return manager;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _lastUserBrightness = 0.5f;
        _lastBatteryPercent = -999;
        _burnPhase = -1;

        _timeFormatter = [[NSDateFormatter alloc] init];
        _timeFormatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        _timeFormatter.dateFormat = AWTimeFormatString();

        _dateFormatter = [[NSDateFormatter alloc] init];
        _dateFormatter.locale = [NSLocale currentLocale];
        NSString *language = [[NSLocale preferredLanguages].firstObject ?: @"" lowercaseString];
        if ([language hasPrefix:@"zh"]) {
            _dateFormatter.dateFormat = @"M月d日 EEEE";
        } else {
            NSString *dateTemplate = [NSDateFormatter dateFormatFromTemplate:@"MMM d EEE"
                                                                      options:0
                                                                       locale:[NSLocale currentLocale]];
            _dateFormatter.dateFormat = (dateTemplate.length > 0) ? dateTemplate : @"MMM d EEE";
        }
    }
    return self;
}

#pragma mark 私有：偏好与系统状态

- (float)aw_ambientBacklightFactor {
    NSString *level = AWPrefString(@"AmbientLevel", @"low");
    if ([level isEqualToString:@"high"]) {
        return 0.10f;
    }
    if ([level isEqualToString:@"medium"]) {
        return 0.06f;
    }
    return 0.035f;
}

- (nullable id)aw_backlightController {
    Class cls = objc_getClass("SBBacklightController");
    if (cls == Nil) {
        return nil;
    }
    SEL sharedSel = NSSelectorFromString(@"sharedInstance");
    if (![cls respondsToSelector:sharedSel]) {
        return nil;
    }
    return ((id (*)(id, SEL))objc_msgSend)((id)cls, sharedSel);
}

/// 当前背光控制器记录的亮度系数；取不到时返回 -1
- (float)aw_currentBacklightFactor {
    id controller = [self aw_backlightController];
    SEL sel = NSSelectorFromString(@"backlightFactor");
    if (controller != nil && [controller respondsToSelector:sel]) {
        return ((float (*)(id, SEL))objc_msgSend)(controller, sel);
    }
    return -1.0f;
}

- (BOOL)aw_isDeviceLocked {
    Class cls = objc_getClass("SBLockScreenManager");
    if (cls == Nil) {
        return NO;
    }
    SEL sharedSel = NSSelectorFromString(@"sharedInstance");
    if (![cls respondsToSelector:sharedSel]) {
        return NO;
    }
    id lockScreenManager = ((id (*)(id, SEL))objc_msgSend)((id)cls, sharedSel);
    if (lockScreenManager == nil) {
        return NO;
    }
    SEL uiLockedSel = NSSelectorFromString(@"isUILocked");
    if ([lockScreenManager respondsToSelector:uiLockedSel]) {
        return ((BOOL (*)(id, SEL))objc_msgSend)(lockScreenManager, uiLockedSel);
    }
    SEL lockedSel = NSSelectorFromString(@"isLocked");
    if ([lockScreenManager respondsToSelector:lockedSel]) {
        return ((BOOL (*)(id, SEL))objc_msgSend)(lockScreenManager, lockedSel);
    }
    return NO;
}

/// 当前是否满足进入 / 保持 AOD 的全部条件
- (BOOL)aw_allowedNow {
    if (!AWPrefBool(@"Enabled", YES)) {
        return NO;
    }
    AWEnsureBatteryMonitoring();
    BOOL charging = AWIsCharging();
    if (AWPrefBool(@"ChargingOnly", NO) && !charging) {
        return NO;
    }
    if (AWPrefBool(@"LowBatteryCutoff", YES) && !charging) {
        float level = AWBatteryLevel();
        if (level >= 0.0f && level < 0.20f) {
            return NO;
        }
    }
    return [self aw_isDeviceLocked];
}

#pragma mark 供 Hook 调用

- (BOOL)isInsideHijackedCall {
    return self.hijackedCallInProgress;
}

- (void)setInsideHijackedCall:(BOOL)inside {
    self.hijackedCallInProgress = inside;
}

- (BOOL)isAODActive {
    return self.aodActive;
}

- (BOOL)isDisplayAsleep {
    return self.displayAsleep;
}

- (float)adjustedBacklightFactorForRequestedFactor:(float)factor {
    if (factor <= kAWBacklightOffThreshold) {
        if (!self.suppressHijack && [self aw_allowedNow]) {
            float ambient = [self aw_ambientBacklightFactor];
            self.displayAsleep = NO;
            AWLog(@"intercept backlight-off request (%.3f) -> ambient %.3f", factor, ambient);
            [self aw_scheduleEnterAOD];
            return ambient;
        }
        if (factor <= 0.001f) {
            self.displayAsleep = YES;
        }
        return factor;
    }

    // 非熄屏请求：记录用户正常亮度（供后备唤醒使用）
    self.displayAsleep = NO;
    if (factor > 0.12f) {
        self.lastUserBrightness = MIN(MAX(factor, 0.05f), 1.0f);
    }
    [self aw_noteScreenOnWithFactor:factor];
    return factor;
}

- (void)noteScreenFullyOn {
    self.displayAsleep = NO;
    if (!self.aodActive) {
        return;
    }
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        AODWakeManager *strongSelf = weakSelf;
        if (strongSelf == nil || !strongSelf.aodActive) {
            return;
        }
        AWLog(@"system turned screen on; leaving AOD");
        [strongSelf aw_exitAODForSystemWake];
    });
}

#pragma mark 私有：进入 / 离开 AOD

- (void)aw_scheduleEnterAOD {
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [weakSelf aw_enterAOD];
    });
}

- (void)aw_enterAOD {
    if (self.aodActive) {
        [self aw_refreshClockForce:NO];
        return;
    }
    if (![self aw_allowedNow]) {
        // 极少数情况下条件已变化（如刚解锁）：不再停留于暗屏，直接真正熄屏
        AWLog(@"enter aborted: conditions changed, forcing real screen-off");
        [self aw_forceBacklightOff];
        return;
    }

    self.aodActive = YES;
    self.ambientAtEntry = [self aw_ambientBacklightFactor];
    self.enteredAt = [NSDate timeIntervalSinceReferenceDate];
    self.tickCount = 0;
    self.burnPhase = -1;
    self.lastBatteryPercent = -999;

    [self aw_buildOverlayIfNeeded];
    [self aw_applyVisibilityPrefs];
    [self aw_applyThemeToOverlay];
    [self aw_refreshClockForce:YES];
    [self aw_refreshBatteryForce:YES];
    [self aw_updateBurnInShift];
    self.overlayWindow.hidden = NO;
    [self aw_startTimer];

    AWLog(@"AOD entered (ambient=%.3f, battery=%.0f%%, charging=%d)",
          self.ambientAtEntry, AWBatteryLevel() * 100.0f, AWIsCharging());
}

- (void)aw_exitAODForSystemWake {
    if (!self.aodActive) {
        return;
    }
    self.aodActive = NO;
    [self aw_stopTimer];
    self.overlayWindow.hidden = YES;
}

/// 因电量 / 设置条件不再满足而退出 AOD：真正熄灭屏幕
- (void)aw_exitAODAndSleep {
    if (!self.aodActive) {
        return;
    }
    self.aodActive = NO;
    [self aw_stopTimer];
    self.overlayWindow.hidden = YES;
    AWLog(@"AOD exited by policy; turning screen off");
    [self aw_forceBacklightOff];
}

- (void)aw_forceBacklightOff {
    self.suppressHijack = YES;
    self.displayAsleep = YES;
    id controller = [self aw_backlightController];
    SEL sel = NSSelectorFromString(@"setBacklightFactor:source:");
    if (controller != nil && [controller respondsToSelector:sel]) {
        ((void (*)(id, SEL, float, long long))objc_msgSend)(controller, sel, 0.0f, 0);
    }
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        weakSelf.suppressHijack = NO;
    });
}

#pragma mark 私有：系统点亮检测

- (void)aw_noteScreenOnWithFactor:(float)factor {
    if (!self.aodActive) {
        return;
    }
    // 宽限期内忽略，避免把「渐暗到环境亮度」的动画过程误判成点亮
    if ([NSDate timeIntervalSinceReferenceDate] - self.enteredAt < kAWEnterGracePeriod) {
        return;
    }
    float threshold = MAX(0.10f, self.ambientAtEntry + 0.035f);
    if (factor <= threshold) {
        return;
    }
    [self noteScreenFullyOn];
}

#pragma mark 私有：双击唤醒

- (void)aw_handleDoubleTap:(UITapGestureRecognizer *)recognizer {
    if (recognizer.state != UIGestureRecognizerStateEnded) {
        return;
    }
    if (!self.aodActive) {
        return;
    }
    if (!AWPrefBool(@"DoubleTapToWake", YES)) {
        return;
    }
    AWLog(@"double tap detected -> waking");
    [self aw_wakeFromAOD];
}

- (void)aw_wakeFromAOD {
    if (!self.aodActive) {
        return;
    }
    self.aodActive = NO;
    self.displayAsleep = NO;
    [self aw_stopTimer];
    self.overlayWindow.hidden = YES;
    self.suppressHijack = YES;

    [self aw_turnBacklightOn];

    // 后备：若 1.2 秒后背光仍未恢复，强制设回正常亮度
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        AODWakeManager *strongSelf = weakSelf;
        if (strongSelf == nil) {
            return;
        }
        strongSelf.suppressHijack = NO;
        float current = [strongSelf aw_currentBacklightFactor];
        if (current >= 0.0f && current < 0.03f) {
            float target = [strongSelf aw_wakeBrightness];
            AWLog(@"wake fallback: backlight still %.3f, forcing %.2f", current, target);
            id controller = [strongSelf aw_backlightController];
            SEL sel = NSSelectorFromString(@"setBacklightFactor:source:");
            if (controller != nil && [controller respondsToSelector:sel]) {
                ((void (*)(id, SEL, float, long long))objc_msgSend)(controller, sel, target, 0);
            }
        }
    });
}

- (float)aw_wakeBrightness {
    return MIN(MAX(self.lastUserBrightness, 0.35f), 1.0f);
}

- (void)aw_turnBacklightOn {
    id controller = [self aw_backlightController];
    if (controller == nil) {
        return;
    }
    SEL fullSel = NSSelectorFromString(@"turnOnScreenFullyWithBacklightSource:");
    if ([controller respondsToSelector:fullSel]) {
        AWLog(@"wake: turnOnScreenFullyWithBacklightSource:0");
        ((void (*)(id, SEL, long long))objc_msgSend)(controller, fullSel, 0);
        return;
    }
    SEL factorSel = NSSelectorFromString(@"setBacklightFactor:source:");
    if ([controller respondsToSelector:factorSel]) {
        AWLog(@"wake: setBacklightFactor fallback");
        ((void (*)(id, SEL, float, long long))objc_msgSend)(controller, factorSel, [self aw_wakeBrightness], 0);
    }
}

#pragma mark 私有：界面构建与刷新

- (void)aw_buildOverlayIfNeeded {
    if (self.overlayWindow != nil) {
        return;
    }
    UIWindow *window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    window.windowLevel = UIWindowLevelAlert + 100.0;
    window.backgroundColor = [UIColor blackColor];
    window.hidden = YES;
    window.rootViewController = [[AODOverlayViewController alloc] init];
    self.overlayWindow = window;

    UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                                action:@selector(aw_handleDoubleTap:)];
    doubleTap.numberOfTapsRequired = 2;
    doubleTap.numberOfTouchesRequired = 1;
    doubleTap.cancelsTouchesInView = YES;
    [window.rootViewController.view addGestureRecognizer:doubleTap];
}

- (nullable AODOverlayView *)aw_overlayView {
    return (AODOverlayView *)self.overlayWindow.rootViewController.view;
}

/// AOD 时钟沿用当前壁纸的字体与颜色（变暗显示），没有壁纸时使用默认超细体
- (void)aw_applyThemeToOverlay {
    AODOverlayView *view = [self aw_overlayView];
    if (view == nil) {
        return;
    }
    AWTheme *theme = [[AWWallpaperStore sharedStore] currentTheme];
    CGFloat scale = view.bounds.size.width / 375.0;
    if (scale < 0.2) scale = 1.0;
    UIFont *font = nil;
    UIColor *color = nil;
    if (theme) {
        font = [theme clockFontForScale:scale * 0.86];
        if (font.pointSize < 60.0) font = [font fontWithSize:60.0];
        color = [theme.color colorWithAlphaComponent:0.86];
    }
    if (!font) {
        font = [UIFont fontWithName:@"HelveticaNeue-UltraLight" size:104.0];
        if (!font) font = [UIFont systemFontOfSize:104.0 weight:UIFontWeightUltraLight];
    }
    if (!color) {
        color = [UIColor colorWithWhite:1.0 alpha:0.90];
    }
    view.timeLabel.font = font;
    view.timeLabel.textColor = color;
    view.dateLabel.textColor = [color colorWithAlphaComponent:0.62];
    view.batteryLabel.textColor = [color colorWithAlphaComponent:0.78];
    [view setNeedsLayout];
}

/// 防烧屏：AOD 每 60 秒把时钟/日期/电量整体平移几像素（8 个位置循环）
- (void)aw_updateBurnInShift {
    AODOverlayView *view = [self aw_overlayView];
    if (view == nil) {
        return;
    }
    NSInteger phase = 0;
    if (AWPrefBool(@"BurnInShift", YES)) {
        phase = (self.tickCount / 120) % 8;   // tick = 0.5s
    }
    if (phase == self.burnPhase) {
        return;
    }
    self.burnPhase = phase;
    static const CGFloat pts[8][2] = {
        { 0.0,  0.0 }, { 3.0,  2.0 }, { 4.0, -1.0 }, { 2.0, -3.0 },
        { -1.0, -4.0 }, { -3.0, -2.0 }, { -4.0,  1.0 }, { -2.0,  3.0 },
    };
    CGAffineTransform t = CGAffineTransformMakeTranslation(pts[phase][0], pts[phase][1]);
    view.timeLabel.transform = t;
    view.dateLabel.transform = t;
    view.batteryLabel.transform = t;
    view.batteryView.transform = t;
}

- (void)aw_applyVisibilityPrefs {
    AODOverlayView *view = [self aw_overlayView];
    if (view == nil) {
        return;
    }
    [view applyShowDate:AWPrefBool(@"ShowDate", YES)
            showBattery:AWPrefBool(@"ShowBattery", YES)
               showHint:AWPrefBool(@"ShowHint", YES)];
}

- (void)aw_refreshClockForce:(BOOL)force {
    AODOverlayView *view = [self aw_overlayView];
    if (view == nil) {
        return;
    }
    NSDate *now = [NSDate date];

    NSString *timeText = [self.timeFormatter stringFromDate:now];
    if (force || timeText == nil || ![timeText isEqualToString:self.lastTimeText]) {
        self.lastTimeText = timeText;
        view.timeLabel.text = timeText;
    }

    NSString *dateText = [self.dateFormatter stringFromDate:now];
    if (force || dateText == nil || ![dateText isEqualToString:self.lastDateText]) {
        self.lastDateText = dateText;
        view.dateLabel.text = dateText;
    }
}

- (void)aw_refreshBatteryForce:(BOOL)force {
    AODOverlayView *view = [self aw_overlayView];
    if (view == nil) {
        return;
    }
    AWEnsureBatteryMonitoring();
    float rawLevel = AWBatteryLevel();
    NSInteger percent = (rawLevel < 0.0f) ? -1 : (NSInteger)lroundf(rawLevel * 100.0f);
    BOOL charging = AWIsCharging();
    if (!force && percent == self.lastBatteryPercent && charging == self.lastCharging) {
        return;
    }
    self.lastBatteryPercent = percent;
    self.lastCharging = charging;

    view.batteryView.level = (rawLevel < 0.0f) ? 0.0 : (CGFloat)rawLevel;
    view.batteryView.charging = charging;
    view.batteryLabel.text = (percent < 0) ? @"--%" : [NSString stringWithFormat:@"%ld%%", (long)percent];
}

#pragma mark 私有：定时器

- (void)aw_startTimer {
    [self aw_stopTimer];
    __weak typeof(self) weakSelf = self;
    NSTimer *timer = [NSTimer timerWithTimeInterval:0.5
                                            repeats:YES
                                              block:^(NSTimer *t) {
                                                  [weakSelf aw_tick];
                                              }];
    self.tickTimer = timer;
    [[NSRunLoop mainRunLoop] addTimer:timer forMode:NSRunLoopCommonModes];
}

- (void)aw_stopTimer {
    [self.tickTimer invalidate];
    self.tickTimer = nil;
}

- (void)aw_tick {
    if (!self.aodActive) {
        [self aw_stopTimer];
        return;
    }

    [self aw_refreshClockForce:NO];
    [self aw_updateBurnInShift];

    // 对账：如果系统通过未 Hook 到的路径把背光调高了，说明屏幕已被点亮，退出 AOD
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    if (now - self.enteredAt > kAWReconcileGracePeriod) {
        float current = [self aw_currentBacklightFactor];
        if (current >= 0.0f && current > self.ambientAtEntry + 0.028f) {
            AWLog(@"backlight rose to %.3f (ambient %.3f); system awake, leaving AOD", current, self.ambientAtEntry);
            [self aw_exitAODForSystemWake];
            return;
        }
    }

    self.tickCount++;
    if (self.tickCount % 20 == 0) {   // 约每 10 秒
        [self aw_refreshBatteryForce:NO];
        [self aw_applyVisibilityPrefs];
        [self aw_applyThemeToOverlay];
        if (![self aw_allowedNow]) {
            [self aw_exitAODAndSleep];
        }
    }
}

@end
