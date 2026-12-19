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

#pragma mark - 内容视图

@implementation AWLockContentView {
    UIImageView *_wallView;
    UIView *_dimView;
    UILabel *_clockLabel;
    UILabel *_dateLabel;
    UIView *_chipRow;
    AWChipLabel *_batteryChip;
    AWChipLabel *_calendarChip;
    AWChipLabel *_weatherChip;
    UIImageView *_depthView;
    UILabel *_hintLabel;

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
    NSString *_hintText;
    BOOL _hintVisible;
}

@synthesize theme = _theme;
@synthesize aodMode = _aodMode;
@synthesize burnInOffset = _burnInOffset;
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

        self.backgroundColor = [UIColor blackColor];
        self.clipsToBounds = YES;
        self.opaque = YES;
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

        _clockLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _clockLabel.textAlignment = NSTextAlignmentCenter;
        _clockLabel.textColor = [UIColor whiteColor];
        _clockLabel.backgroundColor = [UIColor clearColor];
        _clockLabel.lineBreakMode = NSLineBreakByClipping;
        _clockLabel.adjustsFontSizeToFitWidth = YES;
        _clockLabel.minimumScaleFactor = 0.4;
        _clockLabel.numberOfLines = 1;
        [self addSubview:_clockLabel];

        _dateLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _dateLabel.textAlignment = NSTextAlignmentCenter;
        _dateLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.95];
        _dateLabel.backgroundColor = [UIColor clearColor];
        _dateLabel.lineBreakMode = NSLineBreakByClipping;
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

        _hintLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _hintLabel.textAlignment = NSTextAlignmentCenter;
        _hintLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.34];
        _hintLabel.backgroundColor = [UIColor clearColor];
        _hintLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
        _hintLabel.text = @"双击屏幕唤醒";
        _hintLabel.hidden = YES;
        [self addSubview:_hintLabel];
    }
    return self;
}

- (CGFloat)aw_scale {
    CGFloat w = self.bounds.size.width;
    if (w < 10.0) return 1.0;
    CGFloat s = w / 375.0;
    if (s < 0.2) s = 0.2;
    return s;
}

#pragma mark 属性

- (void)setAodMode:(BOOL)mode {
    if (_aodMode == mode) return;
    _aodMode = mode;
    [self aw_applyStyleNow];
    [self aw_updateChips];
}

- (void)setBurnInOffset:(CGPoint)offset {
    if (CGPointEqualToPoint(_burnInOffset, offset)) return;
    _burnInOffset = offset;
    [self setNeedsLayout];
}

- (void)setAnchorY:(CGFloat)y {
    if (fabs(_anchorY - y) < 0.5) return;
    _anchorY = y;
    [self setNeedsLayout];
}

#pragma mark 主题 / 图片

- (void)aw_setDepthImage:(UIImage *)image {
    _depthImage = image;
    _depthView.image = image;
    _depthView.hidden = self.aodMode || !(_theme && _theme.depth && image != nil);
}

- (void)aw_applyStyleNow {
    if (!_theme) return;
    CGFloat s = [self aw_scale];
    UIColor *color = [_theme color];
    UIFont *clockFont = [_theme clockFontForScale:s];
    _clockLabel.font = clockFont;
    _clockLabel.textColor = [color colorWithAlphaComponent:(self.aodMode ? 0.88 : 1.0)];
    _clockLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.35];
    _clockLabel.shadowOffset = CGSizeMake(0.0, 1.5 * s);
    _clockLabel.text = _timeText ?: @"";

    UIFont *dateFont = [UIFont systemFontOfSize:19.0 * s weight:UIFontWeightSemibold];
    _dateLabel.font = dateFont;
    _dateLabel.textColor = [color colorWithAlphaComponent:(self.aodMode ? 0.62 : 0.95)];
    _dateLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.35];
    _dateLabel.shadowOffset = CGSizeMake(0.0, 1.0 * s);
    _dateLabel.text = _dateHidden ? @"" : (_dateText ?: @"");
    _dateLabel.hidden = _dateHidden;

    _dimView.alpha = _theme.dim;
    _dimView.hidden = self.aodMode;
    _wallView.hidden = self.aodMode;
    _depthView.hidden = self.aodMode || !(_theme.depth && _depthImage != nil);

    _hintLabel.hidden = !_hintVisible;
    _hintLabel.font = [UIFont systemFontOfSize:12.0 * s weight:UIFontWeightRegular];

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

    BOOL batteryVisible = self.aodMode ? (_batteryPercent >= 0) : (_showBatteryChip && _batteryPercent >= 0);
    _batteryChip.hidden = !batteryVisible;
    _calendarChip.hidden = self.aodMode || !(_showCalendarChip && _calendarText.length > 0);
    _weatherChip.hidden = self.aodMode || !(_showWeatherChip && _weatherText.length > 0);
    [self setNeedsLayout];
}

- (void)applyTheme:(AWTheme *)theme wallpaper:(UIImage *)wallpaper depth:(UIImage *)depthImage animated:(BOOL)animated {
    if (!theme) return;
    if (animated && _wallView.image != nil && wallpaper != nil && _wallView.image != wallpaper) {
        [self transitionToTheme:theme wallpaper:wallpaper depth:depthImage duration:0.35];
        return;
    }
    _theme = [theme copy];
    if (wallpaper) _wallView.image = wallpaper;
    [self aw_setDepthImage:depthImage];
    [self aw_applyStyleNow];
    [self aw_updateChips];
}

- (void)applyThemeStyle:(AWTheme *)theme animated:(BOOL)animated {
    if (!theme) return;
    _theme = [theme copy];
    _depthView.hidden = self.aodMode || !(_theme.depth && _depthImage != nil);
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

    // 时钟样式与文字淡入淡出切换，同时新壁纸淡入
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

- (void)setHintText:(NSString *)text visible:(BOOL)visible {
    BOOL sameText = (text == _hintText) || (text != nil && _hintText != nil && [text isEqualToString:_hintText]);
    if (sameText && visible == _hintVisible) return;
    _hintText = [text copy];
    _hintVisible = visible;
    _hintLabel.text = _hintText;
    _hintLabel.hidden = !visible;
    [self setNeedsLayout];
}

#pragma mark 布局

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!_theme) return;
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 2.0 || h < 2.0) return;
    CGFloat s = [self aw_scale];
    CGPoint burn = self.aodMode ? _burnInOffset : CGPointZero;

    // 时钟
    UIFont *cf = _clockLabel.font ?: [UIFont systemFontOfSize:92.0 * s];
    CGFloat clockH = ceil(cf.lineHeight);
    CGFloat baseY;
    if (self.aodMode) baseY = h * 0.30;
    else if (self.anchorY > 1.0) baseY = self.anchorY;
    else baseY = h * 0.145;
    CGFloat cy0 = baseY + _theme.offsetY * s;
    _clockLabel.frame = CGRectMake(6.0 * s + burn.x, cy0 - clockH * 0.5 + burn.y, w - 12.0 * s, clockH);

    // 日期
    if (!_dateLabel.hidden && _dateLabel.text.length > 0) {
        UIFont *df = _dateLabel.font ?: [UIFont systemFontOfSize:19.0 * s weight:UIFontWeightSemibold];
        CGFloat dateH = ceil(df.lineHeight);
        CGFloat dy;
        if (self.aodMode) dy = cy0 + clockH * 0.5 - 4.0 * s + dateH * 0.5;
        else dy = cy0 - clockH * 0.5 - 4.0 * s - dateH * 0.5;
        _dateLabel.frame = CGRectMake(8.0 * s + burn.x, dy + burn.y, w - 16.0 * s, dateH);
    }

    // 小组件胶囊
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
    CGFloat chipCy;
    if (self.aodMode) chipCy = h - 92.0 * s;
    else chipCy = cy0 + clockH * 0.5 + 14.0 * s + chipH * 0.5;
    CGFloat x = (w - totalW) * 0.5 + burn.x;
    for (AWChipLabel *c in visible) {
        CGSize cs = [c intrinsicContentSize];
        c.frame = CGRectMake(x, chipCy - cs.height * 0.5 + burn.y, cs.width, cs.height);
        x += cs.width + spacing;
    }

    // 提示
    CGFloat hintH = ceil(_hintLabel.font.lineHeight);
    _hintLabel.frame = CGRectMake(16.0 * s, h - 44.0 * s - hintH * 0.5, w - 32.0 * s, hintH);
}

@end
