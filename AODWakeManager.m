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
#import "AWLockContentView.h"
#import "AWWeather.h"

// 系统请求的背光系数不大于该值时，视为「准备熄屏 / 已熄屏」
static const float kAWBacklightOffThreshold = 0.02f;

// 进入 AOD 后，忽略「系统点亮」通知的宽限时间（等背光渐暗动画结束）
static const NSTimeInterval kAWEnterGracePeriod = 1.5;
// 进入 AOD 后，开始用 backlightFactor 对账的宽限时间
static const NSTimeInterval kAWReconcileGracePeriod = 3.0;

#pragma mark - AOD 窗口根控制器（内容视图复用 AWLockContentView）

@interface AODOverlayViewController : UIViewController
@end

@implementation AODOverlayViewController

- (void)loadView {
    AWLockContentView *v = [[AWLockContentView alloc] initWithFrame:[UIScreen mainScreen].bounds];
    v.aodMode = YES;
    v.userInteractionEnabled = YES;   // 需要接收轻触/双击手势
    self.view = v;
}

- (BOOL)prefersStatusBarHidden {
    return YES;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

- (BOOL)shouldAutorotate {
    return NO;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskPortrait;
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
@property (nonatomic, assign) NSInteger appliedRevision;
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
        _appliedRevision = -1;

        _timeFormatter = [[NSDateFormatter alloc] init];
        _timeFormatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        _timeFormatter.dateFormat = AWTimeFormatString();

        _dateFormatter = [[NSDateFormatter alloc] init];
        _dateFormatter.locale = [NSLocale currentLocale];
        NSString *language = [[NSLocale preferredLanguages].firstObject ?: @"" lowercaseString];
        if ([language hasPrefix:@"zh"]) {
            _dateFormatter.dateFormat = @"M月d日EEE";
        } else {
            NSString *dateTemplate = [NSDateFormatter dateFormatFromTemplate:@"MMM d EEE"
                                                                      options:0
                                                                       locale:[NSLocale currentLocale]];
            _dateFormatter.dateFormat = (dateTemplate.length > 0) ? dateTemplate : @"MMM d EEE";
        }

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(aw_weatherUpdated:)
                                                     name:AWWeatherDidUpdateNotification
                                                   object:nil];
    }
    return self;
}

- (void)aw_weatherUpdated:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.aodActive) return;
        AWLockContentView *content = [self aw_overlayContentView];
        if (!content) return;
        [content setWeatherText:[[AWWeather sharedWeather] widgetText]];
    });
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

/// 设置面板按钮 / 外部请求：如果正在 AOD，先唤醒
- (void)wakeFromAODIfNeeded {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self wakeFromAODIfNeeded]; });
        return;
    }
    if (!self.aodActive) return;
    AWLog(@"external request: waking from AOD");
    [self aw_wakeFromAOD];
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
        [self aw_refreshContentForce:NO];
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
    [self aw_applyThemeToOverlay:NO];
    self.overlayWindow.hidden = NO;
    [self aw_startTimer];

    AWLog(@"AOD entered (ambient=%.3f, battery=%.0f%%, charging=%d, timeout=%lds)",
          self.ambientAtEntry, AWBatteryLevel() * 100.0f, AWIsCharging(), (long)AWPrefInteger(@"AODTimeoutSeconds", 60));
}

- (void)aw_exitAODForSystemWake {
    if (!self.aodActive) {
        return;
    }
    self.aodActive = NO;
    [self aw_stopTimer];
    self.overlayWindow.hidden = YES;
}

/// 因超时 / 电量 / 设置条件不再满足而退出 AOD：真正熄灭屏幕（下次按电源键会正常点亮并再次进入 AOD）
- (void)aw_exitAODAndSleep {
    if (!self.aodActive) {
        return;
    }
    self.aodActive = NO;
    [self aw_stopTimer];
    self.overlayWindow.hidden = YES;
    AWLog(@"AOD exited by policy/timeout; turning screen off");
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

#pragma mark 私有：轻触唤醒（单击 / 双击都立即响应）

- (void)aw_handleWakeGesture:(UIGestureRecognizer *)recognizer {
    if (!self.aodActive) return;
    if (!AWPrefBool(@"DoubleTapToWake", YES)) return;
    if ([recognizer isKindOfClass:[UILongPressGestureRecognizer class]]) {
        if (recognizer.state != UIGestureRecognizerStateBegan) return;
    } else {
        if (recognizer.state != UIGestureRecognizerStateEnded) return;
    }
    // 进入 AOD 的最初 0.25 秒不响应，避免熄屏瞬间的残留触摸立刻把屏幕点醒
    if ([NSDate timeIntervalSinceReferenceDate] - self.enteredAt < 0.25) return;
    AWLog(@"AOD wake gesture (%@)", [recognizer isKindOfClass:[UILongPressGestureRecognizer class]] ? @"touch-down" : @"tap");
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

#pragma mark 私有：AOD 界面（复用 AWLockContentView）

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

    UIView *host = window.rootViewController.view;

    // 触摸按下的瞬间就响应（minimumPressDuration ≈ 0），比等双击判定更快
    UILongPressGestureRecognizer *press = [[UILongPressGestureRecognizer alloc] initWithTarget:self
                                                                                      action:@selector(aw_handleWakeGesture:)];
    press.minimumPressDuration = 0.01;
    press.allowableMovement = 80.0;
    press.cancelsTouchesInView = NO;
    [host addGestureRecognizer:press];

    // 常规单击（也兼容双击的第二下）
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self
                                                                          action:@selector(aw_handleWakeGesture:)];
    tap.numberOfTapsRequired = 1;
    tap.numberOfTouchesRequired = 1;
    tap.cancelsTouchesInView = NO;
    [host addGestureRecognizer:tap];
}

- (nullable AWLockContentView *)aw_overlayContentView {
    id vc = self.overlayWindow.rootViewController;
    if (!vc) return nil;
    UIView *v = ((UIViewController *)vc).view;
    if ([v isKindOfClass:[AWLockContentView class]]) return (AWLockContentView *)v;
    return nil;
}

/// 应用当前壁纸主题到 AOD 内容（仿 iPhone 14 Pro 全天候显示：压暗的壁纸 + 大时钟 + 日期 + 小组件）
- (void)aw_applyThemeToOverlay:(BOOL)animated {
    AWLockContentView *content = [self aw_overlayContentView];
    if (!content) return;
    AWWallpaperStore *store = [AWWallpaperStore sharedStore];
    AWTheme *theme = [store currentTheme];
    if (theme) {
        UIImage *wall = [store fullImageForTheme:theme];
        UIImage *depth = (theme.depth && theme.depthAvailable) ? [store depthImageForTheme:theme] : nil;
        [content applyTheme:theme wallpaper:wall depth:depth animated:animated];
    } else {
        // 还没有壁纸：使用默认主题（纯黑底 + 粗体大字时钟）
        AWTheme *def = [AWTheme themeWithDefaults];
        def.dateStyle = 0;
        [content applyTheme:def wallpaper:nil depth:nil animated:NO];
    }
    content.aodMode = YES;
    self.appliedRevision = [store revision];
    self.lastTimeText = nil;
    self.lastDateText = nil;
    self.lastBatteryPercent = -999;
    self.lastCharging = NO;
    [content setHintText:@"轻触屏幕唤醒" visible:AWPrefBool(@"ShowHint", YES)];
    [self aw_refreshContentForce:YES];
}

- (void)aw_refreshContentForce:(BOOL)force {
    AWLockContentView *content = [self aw_overlayContentView];
    if (!content) return;
    AWTheme *theme = content.theme;
    NSDate *now = [NSDate date];

    NSString *timeText = [self.timeFormatter stringFromDate:now];
    BOOL timeChanged = force || timeText == nil || ![timeText isEqualToString:self.lastTimeText];
    if (timeChanged) self.lastTimeText = timeText;

    BOOL showDate = AWPrefBool(@"ShowDate", YES);
    BOOL dateHidden = !showDate || (theme.dateStyle == 2);
    NSString *dateText = nil;
    if (!dateHidden) {
        if (theme.dateStyle == 0) {
            NSString *base = [self.dateFormatter stringFromDate:now];
            NSString *lunar = AWLunarDateText(now);
            dateText = lunar.length > 0 ? [NSString stringWithFormat:@"%@ · %@", base, lunar] : base;
        } else {
            dateText = AWShortDateText(now);
        }
    }
    BOOL dateChanged = force || ((dateText == self.lastDateText) == NO) ||
                        (dateText != nil && self.lastDateText != nil && ![dateText isEqualToString:self.lastDateText]);
    if (timeChanged || dateChanged) {
        self.lastDateText = [dateText copy];
        [content setTimeText:timeText dateText:dateText dateHidden:dateHidden];
    }

    // 小组件：AOD 下显示电池 +（可选日历/天气）
    [content setWidgetVisibilityBattery:AWPrefBool(@"ShowBattery", YES)
                              calendar:AWPrefBool(@"ShowDate", YES)
                               weather:AWPrefBool(@"WidgetWeather", YES)];

    AWEnsureBatteryMonitoring();
    float rawLevel = AWBatteryLevel();
    NSInteger percent = (rawLevel < 0.0f) ? -1 : (NSInteger)lroundf(rawLevel * 100.0f);
    BOOL charging = AWIsCharging();
    if (force || percent != self.lastBatteryPercent || charging != self.lastCharging) {
        self.lastBatteryPercent = percent;
        self.lastCharging = charging;
        [content setBatteryPercent:percent charging:charging];
    }
    [content setCalendarText:AWShortDateText(now)];
    [content setWeatherText:[[AWWeather sharedWeather] widgetText]];
}

/// 防烧屏：AOD 每 60 秒把整组内容平移几像素（8 个位置循环）；iPhone 6 是 LCD，主要防残影/背光老化
- (void)aw_updateBurnInShift {
    AWLockContentView *content = [self aw_overlayContentView];
    if (content == nil) return;
    NSInteger phase = 0;
    if (AWPrefBool(@"BurnInShift", YES)) {
        phase = (self.tickCount / 120) % 8;   // tick = 0.5s
    }
    if (phase == self.burnPhase) return;
    self.burnPhase = phase;
    static const CGFloat pts[8][2] = {
        { 0.0,  0.0 }, { 3.0,  2.0 }, { 4.0, -1.0 }, { 2.0, -3.0 },
        { -1.0, -4.0 }, { -3.0, -2.0 }, { -4.0,  1.0 }, { -2.0,  3.0 },
    };
    content.burnInOffset = CGPointMake(pts[phase][0], pts[phase][1]);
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

    [self aw_refreshContentForce:NO];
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

    // 长时间无操作自动关闭 AOD（只是暂时熄屏；下次按电源键点亮后会再次进入 AOD）
    NSInteger timeout = AWPrefInteger(@"AODTimeoutSeconds", 60);
    if (timeout > 0 && (now - self.enteredAt) >= (NSTimeInterval)timeout) {
        AWLog(@"AOD idle timeout (%lds) reached", (long)timeout);
        [self aw_exitAODAndSleep];
        return;
    }

    self.tickCount++;
    if (self.tickCount % 20 == 0) {   // 约每 10 秒
        AWWallpaperStore *store = [AWWallpaperStore sharedStore];
        if ([store revision] != self.appliedRevision) {
            [self aw_applyThemeToOverlay:NO];
        }
        [self aw_refreshContentForce:NO];
        [[AWWeather sharedWeather] refreshIfNeeded];
        if (![self aw_allowedNow]) {
            [self aw_exitAODAndSleep];
        }
    }
}

@end
