#import "AWLockContentView.h"
#import <QuartzCore/QuartzCore.h>
#import "AWPrefs.h"

#pragma mark - 小组件胶囊标签

@interface AWChipLabel : UILabel
@property (nonatomic, assign) CGFloat insetScale;
@end

@implementation AWChipLabel
- (CGSize)intrinsicContentSize {
    CGSize s = [super intrinsicContentSize];
    CGFloat sx = 9.0 * self.insetScale;
    CGFloat sy = 4.0 * self.insetScale;
    return CGSizeMake(ceil(s.width + sx * 2.0), ceil(s.height + sy * 2.0));
}
- (void)drawTextInRect:(CGRect)rect {
    CGFloat sx = 9.0 * self.insetScale;
    CGFloat sy = 4.0 * self.insetScale;
    [super drawTextInRect:UIEdgeInsetsInsetRect(rect, UIEdgeInsetsMake(sy, sx, sy, sx))];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.layer.cornerRadius = CGRectGetHeight(self.bounds) * 0.5;
}
@end

#pragma mark - 锁图标（矢量绘制，可开/合）

@interface AWLockGlyphView : UIView
@property (nonatomic, assign) BOOL open;
@end

@implementation AWLockGlyphView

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

- (void)setOpen:(BOOL)open {
    if (_open == open) return;
    _open = open;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    if (w < 4.0 || h < 4.0) return;
    UIColor *c = [UIColor colorWithWhite:1.0 alpha:0.96];

    // 锁体
    CGFloat bodyW = w * 0.64, bodyH = h * 0.42;
    CGRect body = CGRectMake((w - bodyW) * 0.5, h * 0.52, bodyW, bodyH);
    UIBezierPath *bp = [UIBezierPath bezierPathWithRoundedRect:body cornerRadius:bodyH * 0.28];
    [c setFill];
    [bp fill];

    // 锁梁
    CGFloat cx = w * 0.5;
    CGFloat r = bodyW * 0.32;
    CGFloat arcTop = self.open ? h * 0.06 : h * 0.14;
    CGFloat legBottom = body.origin.y + (self.open ? -h * 0.06 : 1.2);
    UIBezierPath *sp = [UIBezierPath bezierPath];
    [sp moveToPoint:CGPointMake(cx - r, legBottom)];
    [sp addLineToPoint:CGPointMake(cx - r, arcTop + r)];
    [sp addArcWithCenter:CGPointMake(cx, arcTop + r) radius:r startAngle:M_PI endAngle:0 clockwise:YES];
    if (self.open) {
        [sp addLineToPoint:CGPointMake(cx + r, arcTop + r + r * 0.75)];   // 开锁：右腿缩短
    } else {
        [sp addLineToPoint:CGPointMake(cx + r, legBottom)];
    }
    sp.lineWidth = MAX(1.3, h * 0.085);
    sp.lineCapStyle = kCGLineCapRound;
    [c setStroke];
    [sp stroke];
}

@end

#pragma mark - 内容视图

@implementation AWLockContentView {
    UIImageView *_wallView;
    UIView *_dimView;
    UIView *_wakeShade;
    UILabel *_clockLabel;
    UILabel *_dateLabel;
    UIView *_chipRow;
    AWChipLabel *_batteryChip;
    AWChipLabel *_calendarChip;
    AWChipLabel *_weatherChip;
    UIImageView *_depthView;
    UIView *_lockPill;
    AWLockGlyphView *_lockGlyph;
    BOOL _lockPillShown;

    UIImage *_depthImage;
    NSString *_timeText;
    NSString *_dateText;
    BOOL _dateHidden;
    NSString *_calendarText;
    NSString *_weatherText;
    NSInteger _batteryPercent;
    BOOL _charging;
    BOOL _showBatteryChip;
    BOOL _showCalendarChip;
    BOOL _showWeatherChip;
    NSString *_clockFontKey;
}

@synthesize theme = _theme;
@synthesize anchorY = _anchorY;

- (AWChipLabel *)aw_newChip {
    AWChipLabel *c = [[AWChipLabel alloc] initWithFrame:CGRectZero];
    c.insetScale = 1.0;
    c.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    c.textColor = [UIColor colorWithWhite:1.0 alpha:0.95];
    c.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.16];
    c.textAlignment = NSTextAlignmentCenter;
    c.lineBreakMode = NSLineBreakByClipping;
    c.layer.masksToBounds = YES;
    c.hidden = YES;
    return c;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _batteryPercent = -999;
        _showBatteryChip = YES;
        _showCalendarChip = YES;
        _showWeatherChip = YES;
        _dateHidden = NO;

        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = YES;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        CGRect b = self.bounds;
        UIViewAutoresizing flex = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        _wallView = [[UIImageView alloc] initWithFrame:b];
        _wallView.contentMode = UIViewContentModeScaleAspectFill;
        _wallView.clipsToBounds = YES;
        _wallView.userInteractionEnabled = NO;
        _wallView.autoresizingMask = flex;
        [self addSubview:_wallView];

        _dimView = [[UIView alloc] initWithFrame:b];
        _dimView.backgroundColor = [UIColor blackColor];
        _dimView.alpha = 0.12;
        _dimView.userInteractionEnabled = NO;
        _dimView.autoresizingMask = flex;
        [self addSubview:_dimView];

        // 开屏动画时盖在壁纸之上、文字之下：淡出即“壁纸从黑幕中亮起”
        _wakeShade = [[UIView alloc] initWithFrame:b];
        _wakeShade.backgroundColor = [UIColor blackColor];
        _wakeShade.alpha = 0.0;
        _wakeShade.hidden = YES;
        _wakeShade.userInteractionEnabled = NO;
        _wakeShade.autoresizingMask = flex;
        [self addSubview:_wakeShade];

        _clockLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _clockLabel.textAlignment = NSTextAlignmentCenter;
        _clockLabel.textColor = [UIColor whiteColor];
        _clockLabel.backgroundColor = [UIColor clearColor];
        _clockLabel.lineBreakMode = NSLineBreakByClipping;
        _clockLabel.adjustsFontSizeToFitWidth = NO;
        _clockLabel.numberOfLines = 1;
        [self addSubview:_clockLabel];

        _dateLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _dateLabel.textAlignment = NSTextAlignmentCenter;
        _dateLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.92];
        _dateLabel.backgroundColor = [UIColor clearColor];
        _dateLabel.lineBreakMode = NSLineBreakByClipping;
        _dateLabel.adjustsFontSizeToFitWidth = YES;
        _dateLabel.minimumScaleFactor = 0.7;
        _dateLabel.numberOfLines = 1;
        [self addSubview:_dateLabel];

        _chipRow = [[UIView alloc] initWithFrame:CGRectZero];
        _chipRow.backgroundColor = [UIColor clearColor];
        _chipRow.userInteractionEnabled = NO;
        [self addSubview:_chipRow];
        _batteryChip = [self aw_newChip];
        _calendarChip = [self aw_newChip];
        _weatherChip = [self aw_newChip];
        [_chipRow addSubview:_batteryChip];
        [_chipRow addSubview:_calendarChip];
        [_chipRow addSubview:_weatherChip];

        _depthView = [[UIImageView alloc] initWithFrame:b];
        _depthView.contentMode = UIViewContentModeScaleAspectFill;
        _depthView.clipsToBounds = YES;
        _depthView.userInteractionEnabled = NO;
        _depthView.autoresizingMask = flex;
        _depthView.hidden = YES;
        [self addSubview:_depthView];

        // v5.8：顶部“灵动岛”胶囊 + 锁图标
        _lockPill = [[UIView alloc] initWithFrame:CGRectZero];
        _lockPill.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.74];
        _lockPill.layer.masksToBounds = YES;
        _lockPill.userInteractionEnabled = NO;
        _lockPill.hidden = YES;
        _lockGlyph = [[AWLockGlyphView alloc] initWithFrame:CGRectZero];
        [_lockPill addSubview:_lockGlyph];
        [self addSubview:_lockPill];
    }
    return self;
}

#pragma mark - 顶部胶囊锁标

- (void)resetLockBadge {
    _lockPillShown = NO;
    [_lockPill.layer removeAllAnimations];
    [_lockGlyph.layer removeAllAnimations];
    _lockPill.hidden = YES;
    _lockPill.alpha = 0.0;
    _lockPill.transform = CGAffineTransformIdentity;
    _lockGlyph.open = NO;
    _lockGlyph.alpha = 1.0;
    _lockGlyph.transform = CGAffineTransformIdentity;
}

/// 锁屏出现：胶囊从短变长（“刘海变长”）+ 锁图标弹入
- (void)playLockBadgeAppear {
    if (!_theme) return;
    [self layoutIfNeeded];
    if (CGRectGetWidth(_lockPill.bounds) < 8.0) return;
    _lockPillShown = YES;
    _lockGlyph.open = NO;
    _lockPill.hidden = NO;
    _lockPill.alpha = 0.0;
    _lockPill.transform = CGAffineTransformMakeScale(0.28, 0.84);
    _lockGlyph.alpha = 0.0;
    _lockGlyph.transform = CGAffineTransformMakeScale(0.45, 0.45);
    [UIView animateWithDuration:0.60
                          delay:0.02
         usingSpringWithDamping:0.66
          initialSpringVelocity:0.6
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
                         self->_lockPill.alpha = 1.0;
                         self->_lockPill.transform = CGAffineTransformIdentity;
                         self->_lockGlyph.alpha = 1.0;
                         self->_lockGlyph.transform = CGAffineTransformIdentity;
                     }
                     completion:nil];
}

/// 解锁：锁梁打开 + 胶囊横向拉长并淡出
- (void)playLockBadgeUnlock {
    if (!_theme || _lockPill.hidden) return;
    [self layoutIfNeeded];
    CGFloat s = [self aw_scale];
    _lockPillShown = NO;
    _lockGlyph.open = YES;
    _lockGlyph.transform = CGAffineTransformMakeTranslation(0.0, 1.0 * s);
    [UIView animateWithDuration:0.40
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
                         self->_lockPill.transform = CGAffineTransformMakeScale(1.42, 1.0);
                         self->_lockPill.alpha = 0.0;
                         self->_lockGlyph.transform = CGAffineTransformMakeTranslation(0.0, -2.2 * s);
                     }
                     completion:^(BOOL finished) {
                         self->_lockPill.hidden = YES;
                         self->_lockPill.transform = CGAffineTransformIdentity;
                         self->_lockGlyph.open = NO;
                         self->_lockGlyph.alpha = 1.0;
                         self->_lockGlyph.transform = CGAffineTransformIdentity;
                     }];
}

- (CGFloat)aw_scale {
    CGFloat w = self.bounds.size.width;
    if (w < 10.0) return 1.0;
    CGFloat s = w / 375.0;
    if (s < 0.2) s = 0.2;
    return s;
}

/// 时钟目标宽度占可用宽度的比例（默认 0.88，铺满锁屏）
- (CGFloat)aw_widthFactor {
    CGFloat f = 0.88 * (_theme ? _theme.scale : 1.0);
    if (f < 0.35) f = 0.35;
    if (f > 1.30) f = 1.30;
    return f;
}

#pragma mark 属性

- (void)setAnchorY:(CGFloat)y {
    if (fabs(_anchorY - y) < 0.5) return;
    _anchorY = y;
    [self setNeedsLayout];
}

#pragma mark 主题 / 图片

- (void)aw_setDepthImage:(UIImage *)image {
    _depthImage = image;
    _depthView.image = image;
    _depthView.hidden = !(_theme && _theme.depth && image != nil);
}

- (void)aw_applyStyleNow {
    if (!_theme) return;
    CGFloat s = [self aw_scale];
    UIColor *color = [_theme color];

    // 复位过渡状态，避免动画被打断后停在半途
    _wakeShade.hidden = YES;
    _wakeShade.alpha = 0.0;
    _clockLabel.transform = CGAffineTransformIdentity;
    _clockLabel.alpha = 1.0;
    _dateLabel.alpha = 1.0;
    _chipRow.alpha = 1.0;

    _clockLabel.textColor = color;
    _clockLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.30];
    _clockLabel.shadowOffset = CGSizeMake(0.0, 2.0 * s);
    _clockLabel.text = _timeText ?: @"";

    _dateLabel.font = [UIFont systemFontOfSize:17.0 * s weight:UIFontWeightBold];
    _dateLabel.textColor = [color colorWithAlphaComponent:0.94];
    _dateLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.34];
    _dateLabel.shadowOffset = CGSizeMake(0.0, 1.0 * s);
    _dateLabel.text = _dateHidden ? @"" : (_dateText ?: @"");
    _dateLabel.hidden = _dateHidden;

    _dimView.alpha = _theme.dim;
    _dimView.hidden = (_wallView.image == nil);
    _wallView.hidden = NO;
    _depthView.hidden = !(_theme.depth && _depthImage != nil);

    UIFont *chipFont = [UIFont systemFontOfSize:13.0 * s weight:UIFontWeightSemibold];
    for (AWChipLabel *chip in @[_batteryChip, _calendarChip, _weatherChip]) {
        chip.font = chipFont;
        chip.insetScale = s;
        [chip invalidateIntrinsicContentSize];
    }
    [self setNeedsLayout];
}

- (void)aw_updateChips {
    if (!_theme) return;
    if (_batteryPercent >= 0) {
        _batteryChip.text = _charging
            ? [NSString stringWithFormat:@"充电中 %ld%%", (long)_batteryPercent]
            : [NSString stringWithFormat:@"电量 %ld%%", (long)_batteryPercent];
    } else {
        _batteryChip.text = @"电量 --";
    }
    _calendarChip.text = _calendarText ?: @"";
    _weatherChip.text = _weatherText ?: @"";

    _batteryChip.hidden = !(_showBatteryChip && _batteryPercent >= 0);
    _calendarChip.hidden = !(_showCalendarChip && _calendarText.length > 0);
    _weatherChip.hidden = !(_showWeatherChip && _weatherText.length > 0);
    [self setNeedsLayout];
}

- (void)applyTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage animated:(BOOL)animated {
    if (!theme) return;
    if (animated && _wallView.image != nil && wallpaper != nil && _wallView.image != wallpaper) {
        [self transitionToTheme:theme wallpaper:wallpaper depth:depthImage duration:0.35];
        return;
    }
    _theme = [theme copy];
    _clockFontKey = nil;
    // nil 表示“没有自定义壁纸”，背景保持透明，透出系统锁屏壁纸
    _wallView.image = wallpaper;
    [self aw_setDepthImage:depthImage];
    [self aw_applyStyleNow];
    [self aw_updateChips];
}

- (void)applyThemeStyle:(AWTheme *)theme animated:(BOOL)animated {
    if (!theme) return;
    _theme = [theme copy];
    _clockFontKey = nil;
    _depthView.hidden = !(_theme.depth && _depthImage != nil);
    if (animated) {
        [UIView transitionWithView:_clockLabel
                          duration:0.22
                           options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                        animations:^{
                            [self aw_applyStyleNow];
                        }
                        completion:nil];
    }
    [self aw_applyStyleNow];
}

- (void)transitionToTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage duration:(NSTimeInterval)duration {
    if (!theme) return;
    _theme = [theme copy];
    _clockFontKey = nil;
    [self aw_setDepthImage:depthImage];

    BOOL canFade = (duration > 0.01 && _wallView.image != nil && wallpaper != nil && _wallView.image != wallpaper);
    if (!canFade) {
        if (wallpaper) _wallView.image = wallpaper;
        [self aw_applyStyleNow];
        [self aw_updateChips];
        return;
    }

    UIImageView *incoming = [[UIImageView alloc] initWithFrame:_wallView.frame];
    incoming.contentMode = UIViewContentModeScaleAspectFill;
    incoming.clipsToBounds = YES;
    incoming.userInteractionEnabled = NO;
    incoming.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    incoming.image = wallpaper;
    incoming.alpha = 0.0;
    [self insertSubview:incoming aboveSubview:_wallView];

    [UIView transitionWithView:_clockLabel
                      duration:duration
                       options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                    animations:^{
                        [self aw_applyStyleNow];
                    }
                    completion:nil];
    [self aw_applyStyleNow];
    [self aw_updateChips];

    [UIView animateWithDuration:duration
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         incoming.alpha = 1.0;
                     }
                     completion:^(BOOL finished) {
                         self->_wallView.image = wallpaper;
                         [incoming removeFromSuperview];
                     }];
}

#pragma mark 开屏过渡动画

- (void)playWakeTransition {
    if (!_theme) return;
    [self layoutIfNeeded];
    CGFloat h = self.bounds.size.height;
    if (h < 10.0) return;

    _wakeShade.hidden = NO;
    _wakeShade.alpha = 1.0;

    // 起始状态：时钟更靠下、略小；从下方 8.5% 屏高处“滑上来”并放大
    CGAffineTransform start = CGAffineTransformMakeTranslation(0.0, h * 0.085);
    start = CGAffineTransformScale(start, 0.86, 0.86);
    _clockLabel.transform = start;
    _clockLabel.alpha = 0.0;
    _dateLabel.alpha = 0.0;
    _chipRow.alpha = 0.0;

    [UIView animateWithDuration:0.42
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self->_wakeShade.alpha = 0.0;
                     }
                     completion:^(BOOL finished) {
                         self->_wakeShade.hidden = YES;
                     }];

    [UIView animateWithDuration:0.62
                          delay:0.0
         usingSpringWithDamping:0.82
          initialSpringVelocity:0.5
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
                         self->_clockLabel.transform = CGAffineTransformIdentity;
                         self->_clockLabel.alpha = 1.0;
                     }
                     completion:nil];

    [UIView animateWithDuration:0.34
                          delay:0.10
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self->_dateLabel.alpha = 1.0;
                         self->_chipRow.alpha = 1.0;
                     }
                     completion:nil];
}

#pragma mark 文本 / 小组件

- (void)setTimeText:(NSString *)time dateText:(NSString *)date dateHidden:(BOOL)dateHidden {
    BOOL sameTime = (time == _timeText) || (time != nil && _timeText != nil && [time isEqualToString:_timeText]);
    BOOL sameDate = (date == _dateText) || (date == nil && _dateText == nil) || (date != nil && _dateText != nil && [date isEqualToString:_dateText]);
    if (sameTime && sameDate && dateHidden == _dateHidden) return;
    _timeText = [time copy];
    _dateText = [date copy];
    _dateHidden = dateHidden;
    _clockLabel.text = _timeText ?: @"";
    _dateLabel.text = _dateHidden ? @"" : (_dateText ?: @"");
    _dateLabel.hidden = _dateHidden;
    [self setNeedsLayout];
}

- (void)setBatteryPercent:(NSInteger)percent charging:(BOOL)charging {
    if (percent == _batteryPercent && charging == _charging) return;
    _batteryPercent = percent;
    _charging = charging;
    [self aw_updateChips];
}

- (void)setCalendarText:(NSString *)text {
    if ((text == _calendarText) || (text != nil && _calendarText != nil && [text isEqualToString:_calendarText])) return;
    _calendarText = [text copy];
    [self aw_updateChips];
}

- (void)setWeatherText:(NSString *)text {
    if ((text == _weatherText) || (text != nil && _weatherText != nil && [text isEqualToString:_weatherText])) return;
    _weatherText = [text copy];
    [self aw_updateChips];
}

- (void)setWidgetVisibilityBattery:(BOOL)battery calendar:(BOOL)calendar weather:(BOOL)weather {
    if (battery == _showBatteryChip && calendar == _showCalendarChip && weather == _showWeatherChip) return;
    _showBatteryChip = battery;
    _showCalendarChip = calendar;
    _showWeatherChip = weather;
    [self aw_updateChips];
}

#pragma mark 布局

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!_theme) return;
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 2.0 || h < 2.0) return;
    CGFloat s = [self aw_scale];

    // ---------- 时钟：按文字实测宽度自动适配字号（iOS 16 风格：大字铺满） ----------
    NSString *sample = (_timeText.length > 0) ? _timeText : @"00:00";
    UIFont *probe = AWFontNamed(_theme.fontName, 100.0);
    CGFloat probeWidth = [sample sizeWithAttributes:@{ NSFontAttributeName: probe }].width;
    if (probeWidth < 1.0) probeWidth = 1.0;
    CGFloat maxW = w - 14.0 * s;
    CGFloat wantW = maxW * [self aw_widthFactor];
    if (wantW > maxW) wantW = maxW;
    if (wantW < w * 0.35) wantW = w * 0.35;
    CGFloat fontSize = 100.0 * wantW / probeWidth;
    NSString *fontKey = [NSString stringWithFormat:@"%@|%.2f|%.1f|%.1f", _theme.fontName, fontSize, w, s];
    if (!_clockFontKey || ![_clockFontKey isEqualToString:fontKey]) {
        _clockFontKey = fontKey;
        _clockLabel.font = AWFontNamed(_theme.fontName, fontSize);
    }

    UIFont *cf = _clockLabel.font ?: AWFontNamed(_theme.fontName, 100.0);
    CGFloat clockH = ceil(cf.lineHeight);
    UIFont *df = _dateLabel.font ?: [UIFont systemFontOfSize:17.0 * s weight:UIFontWeightBold];
    CGFloat dateH = ceil(df.lineHeight);

    CGFloat baseY = (self.anchorY > 1.0) ? self.anchorY : (h * 0.205);
    CGFloat cy0 = baseY + _theme.offsetY * s;

    // 保证日期行不与顶部状态栏重叠
    if (!_dateHidden && _dateLabel.text.length > 0) {
        CGFloat minCy = 30.0 * s + dateH + 2.0 * s + clockH * 0.5;
        if (cy0 < minCy) cy0 = minCy;
    } else {
        CGFloat minCy = 30.0 * s + clockH * 0.5;
        if (cy0 < minCy) cy0 = minCy;
    }

    _clockLabel.frame = CGRectMake(6.0 * s, cy0 - clockH * 0.5, w - 12.0 * s, clockH);

    // ---------- 顶部“刘海”胶囊锁标 ----------
    CGFloat pillH = 24.0 * s;
    CGFloat pillW = 66.0 * s;
    CGFloat pillY = 30.0 * s;
    CGFloat pillLimit = cy0 - clockH * 0.5 - 10.0 * s - ( _dateHidden ? 0.0 : (dateH + 4.0 * s) ) - pillH;
    if (pillY > pillLimit) pillY = MAX(24.0 * s, pillLimit);
    _lockPill.frame = CGRectMake((w - pillW) * 0.5, pillY, pillW, pillH);
    _lockPill.layer.cornerRadius = pillH * 0.5;
    CGFloat glyphH = pillH * 0.66;
    _lockGlyph.frame = CGRectMake((pillW - glyphH) * 0.5, (pillH - glyphH) * 0.5 + 0.5 * s, glyphH, glyphH);

    // ---------- 日期：时钟正上方 ----------
    if (!_dateLabel.hidden && _dateLabel.text.length > 0) {
        CGFloat dy = cy0 - clockH * 0.5 - 2.0 * s - dateH * 0.5;
        _dateLabel.frame = CGRectMake(8.0 * s, dy, w - 16.0 * s, dateH);
    }

    // ---------- 小组件胶囊：时钟下方 ----------
    NSMutableArray *visible = [NSMutableArray arrayWithCapacity:3];
    if (!_batteryChip.hidden) [visible addObject:_batteryChip];
    if (!_calendarChip.hidden) [visible addObject:_calendarChip];
    if (!_weatherChip.hidden) [visible addObject:_weatherChip];
    CGFloat spacing = 6.0 * s;
    CGFloat totalW = 0.0;
    CGFloat chipH = 0.0;
    for (AWChipLabel *c in visible) {
        CGSize cs = [c intrinsicContentSize];
        totalW += cs.width;
        if (cs.height > chipH) chipH = cs.height;
    }
    if (visible.count > 1) totalW += spacing * (CGFloat)(visible.count - 1);
    CGFloat chipCy = cy0 + clockH * 0.5 + 10.0 * s + chipH * 0.5;
    CGFloat x = (w - totalW) * 0.5;
    for (AWChipLabel *c in visible) {
        CGSize cs = [c intrinsicContentSize];
        c.frame = CGRectMake(x, chipCy - cs.height * 0.5, cs.width, cs.height);
        x += cs.width + spacing;
    }
}

@end
