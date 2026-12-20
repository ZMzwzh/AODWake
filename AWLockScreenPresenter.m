#import "AWLockScreenPresenter.h"
#import "AWWallpaperStore.h"
#import "AWWeather.h"
#import "AWLockContentView.h"
#import "AWGalleryViewController.h"
#import "AWPrefs.h"

#pragma mark - 轻量视图工具

static NSString *AWClassName(id obj) {
    if (!obj) return @"";
    Class c = object_getClass(obj);
    const char *n = c ? class_getName(c) : NULL;
    return n ? [NSString stringWithUTF8String:n] : @"";
}

static void AWCollectViews(UIView *v, NSMutableArray *out, int depth) {
    if (!v || depth > 60) return;
    [out addObject:v];
    NSArray *subs = v.subviews;
    NSUInteger n = subs.count;
    for (NSUInteger i = 0; i < n; i++) {
        AWCollectViews([subs objectAtIndex:i], out, depth + 1);
    }
}

static BOOL AWViewIsVisible(UIView *v) {
    if (!v) return NO;
    UIWindow *w = v.window;
    if (!w) return NO;
    UIView *cur = v;
    for (int i = 0; i < 40 && cur; i++) {
        if (cur.hidden) return NO;
        if (cur.alpha < 0.02) return NO;
        if (cur == w) break;
        cur = cur.superview;
    }
    CGRect wr = w.bounds;
    CGRect r = [v convertRect:v.bounds toView:w];
    if (r.size.width <= 0.5 || r.size.height <= 0.5) return NO;
    if (r.origin.x + r.size.width <= wr.origin.x) return NO;
    if (r.origin.y + r.size.height <= wr.origin.y) return NO;
    if (r.origin.x >= wr.origin.x + wr.size.width) return NO;
    if (r.origin.y >= wr.origin.y + wr.size.height) return NO;
    return YES;
}

static UIView *AWHostViewFor(UIView *v) {
    UIView *cur = v;
    for (int i = 0; i < 40; i++) {
        UIView *sup = cur.superview;
        if (!sup) break;
        if ([sup isKindOfClass:[UIWindow class]]) break;
        cur = sup;
    }
    return cur;
}

static BOOL AWLooksLikeTime(NSString *s) {
    if (![s isKindOfClass:[NSString class]]) return NO;
    NSUInteger len = s.length;
    if (len < 3 || len > 12) return NO;
    const char *c = [s UTF8String];
    if (!c) return NO;
    int digits = 0, colons = 0, other = 0;
    for (NSUInteger i = 0; i < len; i++) {
        char ch = c[i];
        if (ch >= '0' && ch <= '9') digits++;
        else if (ch == ':') colons++;
        else if (ch == ' ') { }
        else other++;
    }
    return (colons == 1 || colons == 2) && digits >= 3 && other == 0;
}

#pragma mark - 跨进程通知（设置面板 → 打开图库）

static void aw_galleryDarwinCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[AWLockScreenPresenter sharedPresenter] handleOpenGalleryRequest];
    });
}

#pragma mark - 呈现器

@implementation AWLockScreenPresenter {
    NSTimer *_timer;
    __weak UIView *_dateView;
    __weak UIView *_timeView;
    __weak UIView *_dateSysLabel;
    __weak UIView *_host;
    AWLockContentView *_content;
    UILongPressGestureRecognizer *_longPress;

    BOOL _started;
    BOOL _showing;
    BOOL _needsScan;
    BOOL _wasShowing;
    BOOL _hasShownBefore;
    NSInteger _tick;
    NSInteger _appliedRevision;
    NSString *_lastClock;
    NSString *_lastDateText;
    NSString *_weatherText;
    AWTheme *_fallbackTheme;
    NSInteger _lastBatteryPercent;
    BOOL _lastCharging;
    NSTimeInterval _lastScanTime;
    NSDateFormatter *_timeFmt;

    // v5.8：逐帧跟随（时钟随锁屏滑动移动）、解锁动画延迟隐藏
    CADisplayLink *_link;
    BOOL _unlocking;
    CGPoint _restDateCenter;
    BOOL _hasRest;
}

+ (instancetype)sharedPresenter {
    static AWLockScreenPresenter *p = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ p = [[self alloc] init]; });
    return p;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _appliedRevision = -1;
        _lastBatteryPercent = -999;
    }
    return self;
}

#pragma mark 启动

- (void)start {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self start]; });
        return;
    }
    if (_started) return;
    _started = YES;

    _timeFmt = [[NSDateFormatter alloc] init];
    _timeFmt.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    _timeFmt.dateFormat = AWTimeFormatString();

    // 0.5s 轻量心跳：仅在锁屏可见时做少量状态比较
    NSTimer *t = [NSTimer timerWithTimeInterval:0.3 target:self selector:@selector(aw_tick) userInfo:nil repeats:YES];
    _timer = t;
    [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];

    // v5.8：60fps 逐帧跟随 —— 读取系统日期视图在容器内的位置偏移，把自定义时钟同步平移，滑动锁屏时跟着走
    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(aw_frameTick)];
    [_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(aw_weatherUpdated:)
                                                 name:AWWeatherDidUpdateNotification
                                               object:nil];

    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    (__bridge const void *)self,
                                    aw_galleryDarwinCallback,
                                    CFSTR("com.qwenwork.aodwake.opengallery"),
                                    NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
    AWLog(@"presenter started");
}

- (void)handleOpenGalleryRequest {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self handleOpenGalleryRequest]; });
        return;
    }
    AWLog(@"open-gallery request from settings");
    if ([AWGalleryViewController isPresented]) return;
    [AWGalleryViewController presentGallery];
}

- (void)noteLockScreenLayout {
    _needsScan = YES;
    if (![NSThread isMainThread]) return;
    // 锁屏刚布局时立刻跑一次 tick：先把系统原时钟藏起来、把自定义时钟挂上，避免先闪出原时间
    dispatch_async(dispatch_get_main_queue(), ^{
        [self aw_tick];
    });
}

- (BOOL)isOverlayShowing {
    return _showing && _content != nil && !_content.hidden;
}

- (void)aw_weatherUpdated:(NSNotification *)note {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self aw_weatherUpdated:note]; });
        return;
    }
    [self aw_updateWeather:NO];
}

#pragma mark 扫描系统时钟/日期标签

- (void)aw_maybeScan {
    NSTimeInterval now = [[NSDate date] timeIntervalSinceReferenceDate];
    if (!_needsScan && (now - _lastScanTime) < 1.5) return;
    _lastScanTime = now;
    _needsScan = NO;

    _dateView = nil;
    _timeView = nil;
    _dateSysLabel = nil;

    NSMutableArray *all = [NSMutableArray arrayWithCapacity:256];
    NSArray *wins = [[UIApplication sharedApplication] windows];
    NSUInteger wn = wins.count;
    for (NSUInteger i = 0; i < wn; i++) {
        id w = [wins objectAtIndex:i];
        if ([w isKindOfClass:[UIView class]]) AWCollectViews(w, all, 0);
    }

    UIView *dv = nil;
    NSUInteger total = all.count;
    for (NSUInteger i = 0; i < total; i++) {
        UIView *v = [all objectAtIndex:i];
        if ([AWClassName(v) isEqualToString:@"SBFLockScreenDateView"]) {
            dv = v;
            // 原生容器被我们整体隐藏，不能只按“可见”筛选；安全启动时退回 5.0 的可见性优先
            if (v.window != nil) {
                if (AWSafeBootActive() || AWViewIsVisible(v)) break;
            }
        }
    }
    if (!dv) return;
    _dateView = dv;

    NSMutableArray *subs = [NSMutableArray arrayWithCapacity:32];
    AWCollectViews(dv, subs, 0);
    UIView *timeCand = nil;
    UIView *dateCand = nil;

    SEL strengthSel = NSSelectorFromString(@"strength");
    SEL stringSel = NSSelectorFromString(@"string");

    // 第一轮：按系统 legibility strength（时钟 0.25 / 日期 0.35）
    for (NSUInteger i = 0; i < subs.count; i++) {
        UIView *v = [subs objectAtIndex:i];
        if (![v respondsToSelector:strengthSel] || ![v respondsToSelector:stringSel]) continue;
        CGFloat st = ((CGFloat (*)(id, SEL))objc_msgSend)(v, strengthSel);
        if (fabs(st - 0.25) < 0.02) {
            if (!timeCand) timeCand = v;
        } else if (fabs(st - 0.35) < 0.02) {
            if (!dateCand) dateCand = v;
        }
    }
    // 第二轮：按文本内容兜底
    if (!timeCand || !dateCand) {
        for (NSUInteger i = 0; i < subs.count; i++) {
            UIView *v = [subs objectAtIndex:i];
            if (v == timeCand || v == dateCand) continue;
            if (![v respondsToSelector:strengthSel] || ![v respondsToSelector:stringSel]) continue;
            CGFloat st = ((CGFloat (*)(id, SEL))objc_msgSend)(v, strengthSel);
            if (st > 1.0) continue;
            id s = ((id (*)(id, SEL))objc_msgSend)(v, stringSel);
            if (![s isKindOfClass:[NSString class]]) continue;
            NSString *str = (NSString *)s;
            if (!timeCand && AWLooksLikeTime(str)) { timeCand = v; continue; }
            if (!dateCand && str.length > 0 && !AWLooksLikeTime(str) && [str rangeOfString:@"%"].location == NSNotFound) {
                dateCand = v;
            }
        }
    }

    _timeView = timeCand;
    _dateSysLabel = dateCand;
    // 一找到系统时钟就立刻隐藏，避免“先看到原时间几秒”
    if (AWPrefBool(@"LockOverlayEnabled", YES)) {
        [self aw_hideNativeLabels:YES];
    }
    AWLog(@"lock scan: timeView=%d dateLabel=%d", timeCand != nil, dateCand != nil);
}

#pragma mark 挂载 / 隐藏

- (NSInteger)aw_zIndexInHost:(UIView *)host {
    NSInteger idx = 0;
    NSArray *subs = host.subviews;
    NSUInteger n = subs.count;
    for (NSUInteger i = 0; i < n; i++) {
        UIView *sv = [subs objectAtIndex:i];
        if (sv == _content) continue;
        NSString *cn = AWClassName(sv);
        if ([cn rangeOfString:@"Wallpaper"].location != NSNotFound ||
            [cn rangeOfString:@"Backdrop"].location != NSNotFound) {
            idx = (NSInteger)i + 1;
        }
    }
    if (idx > (NSInteger)n) idx = (NSInteger)n;
    return idx;
}

- (void)aw_applyWidgetPrefsToContent:(AWLockContentView *)c {
    if (!c) return;
    [c setWidgetVisibilityBattery:AWPrefBool(@"WidgetBattery", YES)
                          calendar:AWPrefBool(@"WidgetCalendar", YES)
                           weather:AWPrefBool(@"WidgetWeather", YES)];
}

- (void)aw_ensureContentInHost:(UIView *)host {
    if (!_content) {
        _content = [[AWLockContentView alloc] initWithFrame:host.bounds];
        _content.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _content.hidden = YES;
        _appliedRevision = -1;
        _lastClock = nil;
        _lastDateText = nil;
        _weatherText = nil;
        _lastBatteryPercent = -999;
        _lastCharging = NO;
    }
    if (_content.superview != host) {
        _hasRest = NO;   // 换了父容器：重新记录日期视图静止基准
        [_content removeFromSuperview];
        NSInteger idx = [self aw_zIndexInHost:host];
        if (idx < 0) idx = 0;
        if (idx > (NSInteger)host.subviews.count) idx = (NSInteger)host.subviews.count;
        [host insertSubview:_content atIndex:idx];
        AWLog(@"lock overlay attached (z=%ld)", (long)idx);
        AWDiagLog(@"lock overlay attached z=%ld host=%@", (long)idx, AWClassName(host));
    }
    if (!CGRectEqualToRect(_content.frame, host.bounds)) {
        _content.frame = host.bounds;
    }
    [self aw_applyWidgetPrefsToContent:_content];
    [self aw_ensureGestureInHost:host];
}

- (void)aw_ensureGestureInHost:(UIView *)host {
    BOOL want = AWPrefBool(@"LongPressGallery", YES);
    if (want) {
        if (!_longPress) {
            _longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(aw_handleLongPress:)];
            _longPress.minimumPressDuration = 0.45;
            _longPress.allowableMovement = 30.0;
            _longPress.cancelsTouchesInView = NO;
            _longPress.delaysTouchesBegan = NO;
            _longPress.delegate = self;
        }
        if (_longPress.view != host) {
            [_longPress.view removeGestureRecognizer:_longPress];
            [host addGestureRecognizer:_longPress];
        }
    } else if (_longPress.view) {
        [_longPress.view removeGestureRecognizer:_longPress];
    }
}

- (void)aw_hideNativeLabels:(BOOL)hide {
    BOOL safe = AWSafeBootActive();
    if (hide) {
        // 5.1 行为：整个原生日期/时钟容器一起隐藏，防止系统重排或刷新时个别标签又露出来
        // 安全启动（5.0 行为）：只隐藏时钟/日期两个标签，不整体隐藏容器
        if (!safe && _dateView && !_dateView.hidden) _dateView.hidden = YES;
        if (_timeView && !_timeView.hidden) _timeView.hidden = YES;
        if (_dateSysLabel && !_dateSysLabel.hidden) _dateSysLabel.hidden = YES;
    } else {
        if (_dateView && _dateView.hidden) _dateView.hidden = NO;
        if (_timeView && _timeView.hidden) _timeView.hidden = NO;
        if (_dateSysLabel && _dateSysLabel.hidden) _dateSysLabel.hidden = NO;
    }
}

/// 锁屏是否仍在窗口层级里。
/// v5.1：不再用“日期视图的几何可见性”判断——滑动解锁/滑出屏幕时日期视图会上移出屏幕或变透明，
/// 旧逻辑会在那一瞬间把自定义时钟一起撤掉；现在只要它还在 window 里就保持挂载，解锁完成后系统
/// 销毁锁屏视图（window 变 nil）才恢复原生状态。
/// v5.7：找到“随锁屏滑动/动画一起变换”的容器 —— host（窗口下的根视图）里包含日期视图的那个直接子视图。
/// 把自定义时钟挂到这个容器里，上滑解锁时它会和原生时钟一起被系统移动/淡出，而不是留在原地被顶掉。
- (UIView *)aw_motionContainerInHost:(UIView *)host forDateView:(UIView *)dv {
    if (!host || !dv) return host;
    if (dv.superview == host) return host;
    UIView *cur = dv;
    int guard = 0;
    while (cur.superview && cur.superview != host && guard < 40) {
        cur = cur.superview;
        guard++;
    }
    if (cur.superview == host) return cur;
    return host;
}

- (BOOL)aw_lockScreenInWindow {
    if (!_dateView) return NO;
    UIView *v = _dateView;
    for (int i = 0; i < 20 && v; i++) {
        if (v.window != nil) return YES;
        if (v.superview == nil) break;
        v = v.superview;
    }
    return _dateView.window != nil;
}

- (void)aw_hideRestoreNative {
    [self aw_hideNativeLabels:NO];
    _hasRest = NO;
    if (_content) {
        _content.hidden = YES;
        _content.transform = CGAffineTransformIdentity;
        _content.alpha = 1.0;
        [_content resetLockBadge];
    }
    if (!_showing && (_content == nil || _content.hidden)) {
        _showing = NO;
        return;
    }
    _showing = NO;
}

/// v5.8：CADisplayLink 逐帧回调。
/// 偏移量在“_content 的父视图坐标系”里计算：
///  - 若父容器本身随锁屏滑动/动画移动，日期视图相对容器位置不变 → 偏移 0，由容器带它走；
///  - 若父容器没动（系统只移动日期视图那层），偏移非 0 → 直接把 _content 平移同样的距离，并同步透明度。
- (void)aw_frameTick {
    if (AWSafeBootActive()) return;
    if (!_showing || !_content || _content.hidden || _unlocking) return;
    UIView *dv = _dateView;
    UIView *box = _content.superview;
    if (!dv || !box || dv.window == nil) return;

    CGPoint c = [dv.superview convertPoint:dv.center toView:box];
    if (c.x == 0.0 && c.y == 0.0) return;
    if (!_hasRest) {
        _restDateCenter = c;
        _hasRest = YES;
    }
    CGFloat dx = c.x - _restDateCenter.x;
    CGFloat dy = c.y - _restDateCenter.y;
    if (fabs(dx) < 0.7 && fabs(dy) < 0.7) {
        _restDateCenter = c;   // 回到原位：更新静止基准
        dx = 0.0;
        dy = 0.0;
    }
    CGAffineTransform t = (fabs(dx) < 0.25 && fabs(dy) < 0.25) ? CGAffineTransformIdentity : CGAffineTransformMakeTranslation(dx, dy);
    if (!CGAffineTransformEqualToTransform(_content.transform, t)) _content.transform = t;

    // 有效透明度：沿日期视图的父链相乘（不含 box 自身）
    CGFloat a = 1.0;
    UIView *v = dv;
    int guard = 0;
    while (v && v != box && guard < 40) {
        a *= v.alpha;
        v = v.superview;
        guard++;
    }
    if (v != box) a = 1.0;
    if (a < 0.03) a = 0.0;
    if (a > 1.0) a = 1.0;
    if (fabs(_content.alpha - a) > 0.01) _content.alpha = a;
}

#pragma mark 主题应用

/// 没有自定义壁纸时使用的默认主题：粗体大时钟 + 农历日期，背景透明显示系统壁纸
- (AWTheme *)aw_fallbackTheme {
    if (!_fallbackTheme) {
        AWTheme *t = [AWTheme themeWithDefaults];
        t.identifier = @"__default__";
        t.file = @"";
        t.fontName = @"system-heavy";
        t.colorHex = @"#FFFFFF";
        t.scale = 1.0;
        t.offsetY = 0.0;
        t.dim = 0.0;
        t.dateStyle = 0;
        t.depth = NO;
        t.depthAvailable = NO;
        _fallbackTheme = t;
    }
    return _fallbackTheme;
}
- (void)aw_applyTheme:(AWTheme *)theme animated:(BOOL)animated {
    if (!_content || !theme) return;
    // v5.7：壁纸功能已移除 —— 锁屏背景始终透出系统壁纸，只应用时钟样式（字体/大小/颜色/日期/位置）
    UIImage *wall = nil;
    UIImage *depth = nil;
    if (animated) {
        [_content transitionToTheme:theme wallpaper:wall depth:depth duration:0.35];
    } else {
        [_content applyTheme:theme wallpaper:wall depth:depth animated:NO];
    }
    _lastClock = nil;
    _lastDateText = nil;
}

- (void)refreshFromStoreAnimated:(BOOL)animated {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self refreshFromStoreAnimated:animated]; });
        return;
    }
    if (!_content) return;
    AWWallpaperStore *store = [AWWallpaperStore sharedStore];
    AWTheme *theme = [store currentTheme];
    if (!theme) {
        [self aw_hideRestoreNative];
        return;
    }
    [self aw_applyTheme:theme animated:animated];
    _appliedRevision = [store revision];
    [self aw_updateClockForce:YES];
    [self aw_updateBatteryAndCalendar];
    [self aw_updateWeather:YES];
}

- (void)refreshWidgets {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self refreshWidgets]; });
        return;
    }
    [self aw_applyWidgetPrefsToContent:_content];
    [self aw_updateWeather:NO];
}

#pragma mark 文本刷新

- (void)aw_updateClockForce:(BOOL)force {
    AWTheme *theme = _content.theme;
    if (!theme) return;
    NSDate *now = [NSDate date];
    NSString *clock = [_timeFmt stringFromDate:now];
    NSString *dateText = AWDateTextForStyle(theme.dateStyle, now);
    BOOL dateHidden = (theme.dateStyle == 2);
    NSString *lastClock = _lastClock ?: @"";
    BOOL sameClock = [clock isEqualToString:lastClock];
    BOOL sameDate = (dateText == _lastDateText) || (dateText != nil && _lastDateText != nil && [dateText isEqualToString:_lastDateText]);
    if (!force && sameClock && sameDate) return;
    _lastClock = [clock copy];
    _lastDateText = [dateText copy];
    [_content setTimeText:clock dateText:dateText dateHidden:dateHidden];
}

- (void)aw_updateBatteryAndCalendar {
    if (!_content) return;
    AWEnsureBatteryMonitoring();
    float lvl = AWBatteryLevel();
    NSInteger percent = (lvl < 0.0f) ? -1 : (NSInteger)lroundf(lvl * 100.0f);
    BOOL charging = AWIsCharging();
    if (percent != _lastBatteryPercent || charging != _lastCharging) {
        _lastBatteryPercent = percent;
        _lastCharging = charging;
        [_content setBatteryPercent:percent charging:charging];
    }
    [_content setCalendarText:AWShortDateText([NSDate date])];
}

- (void)aw_updateWeather:(BOOL)allowRefresh {
    if (!_content) return;
    if (allowRefresh) [[AWWeather sharedWeather] refreshIfNeeded];
    NSString *txt = [[AWWeather sharedWeather] widgetText];
    BOOL same = (txt == _weatherText) || (txt == nil && _weatherText == nil) || (txt != nil && _weatherText != nil && [txt isEqualToString:_weatherText]);
    if (!same) {
        _weatherText = [txt copy];
        [_content setWeatherText:_weatherText];
    }
}

#pragma mark 每 tick 工作

- (void)aw_fixZOrderAndGesture {
    if (_content && _host && _content.superview == _host) {
        NSInteger want = [self aw_zIndexInHost:_host];
        NSInteger have = (NSInteger)[_host.subviews indexOfObject:_content];
        if (have != NSNotFound && have != want) {
            [_content removeFromSuperview];
            if (want < 0) want = 0;
            if (want > (NSInteger)_host.subviews.count) want = (NSInteger)_host.subviews.count;
            [_host insertSubview:_content atIndex:want];
        }
    }
    if (_host) [self aw_ensureGestureInHost:_host];
}

- (void)aw_tick {
    if (![NSThread isMainThread]) return;
    if (_unlocking) { _tick++; return; }   // v5.8：解锁动画播放中，先不隐藏
    if (!AWPrefBool(@"LockOverlayEnabled", YES)) {
        [self aw_hideRestoreNative];
        _wasShowing = NO;
        return;
    }
    // 流畅模式：心跳降到约 0.6s 一次（隔一次 tick 处理一次）
    if (AWPrefBool(@"SmoothMode", NO) && (_tick % 2) == 1) {
        _tick++;
        return;
    }

    if (_needsScan || !_dateView || !_dateView.window) {
        [self aw_maybeScan];
    }
    BOOL lockPresent = AWSafeBootActive()
        ? (_dateView != nil && _dateView.window != nil && AWViewIsVisible(_dateView))   // 5.0 稳定逻辑
        : [self aw_lockScreenInWindow];                                                // 5.1 滑动保持逻辑
    if (!lockPresent) {
        // v5.8：锁屏正在关闭（解锁）—— 先播放“解锁动画”（锁梁打开 + 时间/胶囊淡出放大），动画播完再隐藏
        if (_showing && _content && !_content.hidden && !AWSafeBootActive()) {
            _unlocking = YES;
            [_content playLockBadgeUnlock];
            [UIView animateWithDuration:0.36
                                  delay:0.0
                                options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                             animations:^{
                                 _content.transform = CGAffineTransformScale(_content.transform, 1.08, 1.08);
                                 _content.alpha = 0.0;
                             }
                             completion:^(BOOL finished) {
                                 self->_unlocking = NO;
                                 [self aw_hideRestoreNative];
                             }];
            _wasShowing = NO;
            _tick++;
            return;
        }
        [self aw_hideRestoreNative];
        _wasShowing = NO;
        _tick++;
        return;
    }

    UIView *host = AWHostViewFor(_dateView);
    if (!host) {
        [self aw_hideRestoreNative];
        _wasShowing = NO;
        return;
    }
    // v5.7：挂到日期视图所在的动作容器里（随滑动一起移动），找不到时退回 host
    UIView *container = [self aw_motionContainerInHost:host forDateView:_dateView];
    if (!container) container = host;
    if (_host != container) {
        AWDiagLog(@"overlay container -> %@ (host=%@)", AWClassName(container), AWClassName(host));
    }
    _host = container;
    [self aw_ensureContentInHost:container];
    if (!_content) return;

    AWWallpaperStore *store = [AWWallpaperStore sharedStore];
    AWTheme *theme = [store currentTheme];
    if (!theme) {
        // 还没有配置壁纸：依旧显示 iOS 16 风格粗体大时钟 + 农历日期 + 小组件，背景透出系统壁纸
        theme = [self aw_fallbackTheme];
    }

    NSInteger rev = [store revision];
    if (rev != _appliedRevision) {
        [self aw_applyTheme:theme animated:(_showing && _appliedRevision >= 0)];
        _appliedRevision = rev;
    }

    // 对齐系统原生时钟的中心位置
    if (_timeView && _timeView.window && _content.window) {
        CGRect tr = [_timeView convertRect:_timeView.bounds toView:_content];
        if (tr.size.height > 2.0) _content.anchorY = CGRectGetMidY(tr);
    }

    BOOL justAppeared = !_wasShowing;   // 锁屏刚从不可见变为可见（按电源键点亮 / 锁屏出现）
    // 5.1：锁屏还在窗口里就始终由自定义时钟接管；安全启动：仅当内容确实挂在锁屏宿主上时才隐藏原生标签
    if (AWSafeBootActive()) {
        if (_content.superview == container && _content.window != nil) {
            [self aw_hideNativeLabels:YES];
        } else {
            [self aw_hideNativeLabels:NO];
        }
    } else {
        [self aw_hideNativeLabels:YES];
    }
    _content.hidden = NO;
    _showing = YES;

    [self aw_updateClockForce:NO];

    if (_hasShownBefore && justAppeared) {
        // 开屏过渡动画：黑幕淡出 + 时钟滑上来并放大 + 日期与小组件渐显
        [_content playWakeTransition];
        [_content playLockBadgeAppear];   // v5.8：胶囊由短变长 + 锁图标弹入
    } else if (!_hasShownBefore) {
        _hasShownBefore = YES;
        [_content playLockBadgeAppear];
    }
    _wasShowing = YES;

    _tick++;
    if ((_tick % 10) == 0) {
        [self aw_updateBatteryAndCalendar];
        [self aw_updateWeather:YES];
        [self aw_fixZOrderAndGesture];
    } else if ((_tick % 4) == 0) {
        [self aw_updateWeather:NO];
    }
}

#pragma mark 长按手势

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer == _longPress) {
        return _showing && _content != nil && !_content.hidden && AWPrefBool(@"LongPressGallery", YES);
    }
    return YES;
}

- (void)aw_handleLongPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    if (!_showing || !_content || _content.hidden) return;
    if ([AWGalleryViewController isPresented]) return;
    AWLog(@"long press on lock screen -> opening gallery");
    [AWGalleryViewController presentGallery];
}

@end
