#import "AWEditorSheetView.h"
#import <QuartzCore/QuartzCore.h>
#import "AWPrefs.h"

static UIColor *AWEditorAccent(void) {
    return [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1.0];
}

@implementation AWEditorSheetView {
    AWTheme *_theme;
    CGFloat _width;
    UIScrollView *_scroll;
    UIView *_content;
    NSMutableArray *_fontButtons;
    NSMutableArray *_colorButtons;
    UIButton *_batteryBtn;
    UIButton *_calendarBtn;
    UIButton *_weatherBtn;
    BOOL _wb;
    BOOL _wc;
    BOOL _ww;
}

+ (CGFloat)preferredHeight {
    return 442.0;
}

- (instancetype)initWithTheme:(AWTheme *)theme width:(CGFloat)width {
    self = [super initWithFrame:CGRectMake(0, 0, width, [AWEditorSheetView preferredHeight])];
    if (self) {
        _theme = theme;
        _width = width;
        _fontButtons = [NSMutableArray array];
        _colorButtons = [NSMutableArray array];
        _wb = AWPrefBool(@"WidgetBattery", YES);
        _wc = AWPrefBool(@"WidgetCalendar", YES);
        _ww = AWPrefBool(@"WidgetWeather", YES);

        self.backgroundColor = [UIColor colorWithRed:0.105 green:0.105 blue:0.118 alpha:0.985];
        self.layer.cornerRadius = 18.0;
        self.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
        self.layer.masksToBounds = YES;

        [self aw_buildHeader];
        [self aw_buildContent];
    }
    return self;
}

#pragma mark 顶部栏

- (void)aw_buildHeader {
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(0, 13.0, _width, 22.0)];
    title.text = @"自定锁屏";
    title.textAlignment = NSTextAlignmentCenter;
    title.textColor = [UIColor whiteColor];
    title.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    [self addSubview:title];

    UIButton *done = [UIButton buttonWithType:UIButtonTypeSystem];
    done.frame = CGRectMake(_width - 72.0, 6.0, 60.0, 36.0);
    [done setTitle:@"完成" forState:UIControlStateNormal];
    [done setTitleColor:AWEditorAccent() forState:UIControlStateNormal];
    done.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    [done addTarget:self action:@selector(aw_doneTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:done];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 45.0, _width, 0.5)];
    line.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self addSubview:line];
}

- (UILabel *)aw_sectionLabel:(NSString *)text y:(CGFloat)y {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16.0, y, _width - 32.0, 16.0)];
    l.text = text;
    l.textColor = [UIColor colorWithWhite:1.0 alpha:0.45];
    l.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    [_content addSubview:l];
    return l;
}

#pragma mark 内容

- (void)aw_buildContent {
    CGFloat H = self.bounds.size.height;
    _scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 46.0, _width, H - 46.0)];
    _scroll.showsVerticalScrollIndicator = NO;
    _scroll.alwaysBounceVertical = YES;
    _scroll.backgroundColor = [UIColor clearColor];
    [self addSubview:_scroll];

    _content = [[UIView alloc] initWithFrame:CGRectMake(0, 0, _width, H)];
    _content.backgroundColor = [UIColor clearColor];
    [_scroll addSubview:_content];

    CGFloat y = 8.0;

    // ---------- 字体 ----------
    [self aw_sectionLabel:@"字体" y:y];
    y += 20.0;
    {
        CGFloat chipW = 84.0, chipH = 58.0, gap = 8.0;
        UIScrollView *row = [[UIScrollView alloc] initWithFrame:CGRectMake(0, y, _width, chipH + 4.0)];
        row.showsHorizontalScrollIndicator = NO;
        row.alwaysBounceHorizontal = YES;
        NSArray *fonts = [AWTheme fontChoices];
        for (NSUInteger i = 0; i < fonts.count; i++) {
            NSDictionary *d = [fonts objectAtIndex:i];
            UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
            b.frame = CGRectMake(14.0 + (CGFloat)i * (chipW + gap), 2.0, chipW, chipH);
            b.tag = (NSInteger)i;
            b.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
            b.layer.cornerRadius = 12.0;
            b.layer.borderWidth = 2.0;
            b.layer.borderColor = [UIColor clearColor].CGColor;
            [b setTitle:@"12:30" forState:UIControlStateNormal];
            [b setTitleColor:[UIColor colorWithWhite:1.0 alpha:0.95] forState:UIControlStateNormal];
            b.titleLabel.font = AWFontNamed([d objectForKey:@"name"], 21.0);
            b.titleLabel.adjustsFontSizeToFitWidth = YES;
            b.titleLabel.minimumScaleFactor = 0.5;
            [b addTarget:self action:@selector(aw_fontTapped:) forControlEvents:UIControlEventTouchUpInside];
            [row addSubview:b];
            [_fontButtons addObject:b];
        }
        row.contentSize = CGSizeMake(14.0 + (CGFloat)fonts.count * (chipW + gap) + 6.0, chipH + 4.0);
        [_content addSubview:row];
        y += chipH + 4.0 + 8.0;
    }

    // ---------- 颜色 ----------
    [self aw_sectionLabel:@"颜色" y:y];
    y += 20.0;
    {
        CGFloat sw = 28.0, sgap = 12.0;
        UIScrollView *row = [[UIScrollView alloc] initWithFrame:CGRectMake(0, y, _width, sw + 12.0)];
        row.showsHorizontalScrollIndicator = NO;
        row.alwaysBounceHorizontal = YES;
        NSArray *colors = [AWTheme colorChoices];
        for (NSUInteger i = 0; i < colors.count; i++) {
            NSDictionary *d = [colors objectAtIndex:i];
            UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
            b.frame = CGRectMake(14.0 + (CGFloat)i * (sw + sgap), 6.0, sw, sw);
            b.tag = (NSInteger)i;
            b.backgroundColor = AWColorFromHex([d objectForKey:@"hex"], 1.0);
            b.layer.cornerRadius = sw * 0.5;
            b.layer.borderWidth = 2.5;
            b.layer.borderColor = [UIColor clearColor].CGColor;
            [b addTarget:self action:@selector(aw_colorTapped:) forControlEvents:UIControlEventTouchUpInside];
            [row addSubview:b];
            [_colorButtons addObject:b];
        }
        row.contentSize = CGSizeMake(14.0 + (CGFloat)colors.count * (sw + sgap) + 6.0, sw + 12.0);
        [_content addSubview:row];
        y += sw + 12.0 + 6.0;
    }

    // ---------- 滑块 ----------
    {
        UISlider *s1 = [self aw_sliderWithTitle:@"时钟大小" y:y min:0.70 max:1.35 value:_theme.scale action:@selector(aw_sizeChanged:)];
        s1.tag = 1;
        y += 38.0;
        UISlider *s2 = [self aw_sliderWithTitle:@"时钟位置" y:y min:-90.0 max:90.0 value:_theme.offsetY action:@selector(aw_offsetChanged:)];
        s2.tag = 2;
        y += 38.0;
        UISlider *s3 = [self aw_sliderWithTitle:@"壁纸压暗" y:y min:0.0 max:0.70 value:_theme.dim action:@selector(aw_dimChanged:)];
        s3.tag = 3;
        y += 42.0;
    }

    // ---------- 日期 ----------
    {
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16.0, y, 80.0, 32.0)];
        l.text = @"日期";
        l.textColor = [UIColor colorWithWhite:1.0 alpha:0.72];
        l.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
        [_content addSubview:l];

        NSInteger ds = _theme.dateStyle;
        if (ds < 0) ds = 0;
        if (ds > 2) ds = 2;
        UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[ @"含农历", @"仅日期", @"隐藏" ]];
        seg.frame = CGRectMake(96.0, y + 1.0, _width - 96.0 - 16.0, 30.0);
        seg.selectedSegmentIndex = ds;
        [seg addTarget:self action:@selector(aw_dateChanged:) forControlEvents:UIControlEventValueChanged];
        [_content addSubview:seg];
        y += 40.0;
    }

    // ---------- 小组件 ----------
    {
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16.0, y + 4.0, 80.0, 24.0)];
        l.text = @"小组件";
        l.textColor = [UIColor colorWithWhite:1.0 alpha:0.72];
        l.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
        [_content addSubview:l];

        NSArray *titles = @[ @"电池", @"日历", @"天气" ];
        NSMutableArray *btns = [NSMutableArray array];
        for (NSUInteger i = 0; i < 3; i++) {
            UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
            b.frame = CGRectMake(96.0 + (CGFloat)i * 74.0, y, 66.0, 32.0);
            b.tag = (NSInteger)i;
            b.layer.cornerRadius = 16.0;
            [b setTitle:[titles objectAtIndex:i] forState:UIControlStateNormal];
            b.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
            [b addTarget:self action:@selector(aw_widgetTapped:) forControlEvents:UIControlEventTouchUpInside];
            [_content addSubview:b];
            [btns addObject:b];
        }
        _batteryBtn = [btns objectAtIndex:0];
        _calendarBtn = [btns objectAtIndex:1];
        _weatherBtn = [btns objectAtIndex:2];
        [self aw_refreshWidgetButtons];
        y += 42.0;
    }

    // ---------- 景深 ----------
    {
        UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(16.0, y, 200.0, 20.0)];
        t.text = @"景深效果（人像置于时间之前）";
        t.textColor = [UIColor whiteColor];
        t.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
        [_content addSubview:t];

        UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(16.0, y + 20.0, _width - 90.0, 16.0)];
        sub.text = _theme.depthAvailable ? @"人像置于时间之前（人脸区域近似）" : @"此壁纸未检测到可与人像重叠的人脸";
        sub.textColor = [UIColor colorWithWhite:1.0 alpha:0.45];
        sub.font = [UIFont systemFontOfSize:11.0];
        [_content addSubview:sub];

        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectMake(_width - 16.0 - 51.0, y + 2.0, 51.0, 31.0)];
        sw.onTintColor = [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:1.0];
        sw.enabled = _theme.depthAvailable;
        sw.on = _theme.depthAvailable && _theme.depth;
        [sw addTarget:self action:@selector(aw_depthChanged:) forControlEvents:UIControlEventValueChanged];
        [_content addSubview:sw];
        y += 64.0;
    }

    _content.frame = CGRectMake(0, 0, _width, y + 12.0);
    _scroll.contentSize = CGSizeMake(_width, y + 12.0);

    [self aw_refreshSelection];
}

- (UISlider *)aw_sliderWithTitle:(NSString *)title y:(CGFloat)y min:(CGFloat)min max:(CGFloat)max value:(CGFloat)value action:(SEL)action {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(16.0, y, 80.0, 34.0)];
    l.text = title;
    l.textColor = [UIColor colorWithWhite:1.0 alpha:0.72];
    l.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
    [_content addSubview:l];

    UISlider *s = [[UISlider alloc] initWithFrame:CGRectMake(96.0, y, _width - 96.0 - 16.0, 34.0)];
    s.minimumValue = (float)min;
    s.maximumValue = (float)max;
    s.value = (float)value;
    s.minimumTrackTintColor = [UIColor colorWithWhite:0.95 alpha:1.0];
    s.maximumTrackTintColor = [UIColor colorWithWhite:1.0 alpha:0.22];
    s.continuous = YES;
    [s addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    [_content addSubview:s];
    return s;
}

#pragma mark 选中态

- (void)aw_refreshSelection {
    NSArray *fonts = [AWTheme fontChoices];
    for (NSUInteger i = 0; i < _fontButtons.count && i < fonts.count; i++) {
        UIButton *b = [_fontButtons objectAtIndex:i];
        BOOL sel = [[[fonts objectAtIndex:i] objectForKey:@"name"] isEqualToString:_theme.fontName];
        b.layer.borderColor = (sel ? [UIColor whiteColor] : [UIColor clearColor]).CGColor;
        b.backgroundColor = [UIColor colorWithWhite:1.0 alpha:(sel ? 0.20 : 0.08)];
    }
    NSArray *colors = [AWTheme colorChoices];
    for (NSUInteger i = 0; i < _colorButtons.count && i < colors.count; i++) {
        UIButton *b = [_colorButtons objectAtIndex:i];
        BOOL sel = [[[colors objectAtIndex:i] objectForKey:@"hex"] caseInsensitiveCompare:_theme.colorHex] == NSOrderedSame;
        b.layer.borderColor = (sel ? [UIColor colorWithWhite:1.0 alpha:0.95] : [UIColor colorWithWhite:1.0 alpha:0.18]).CGColor;
        b.transform = sel ? CGAffineTransformMakeScale(1.16, 1.16) : CGAffineTransformIdentity;
    }
}

- (void)aw_styleToggle:(UIButton *)b on:(BOOL)on {
    b.backgroundColor = on ? [UIColor colorWithWhite:0.96 alpha:1.0] : [UIColor colorWithWhite:1.0 alpha:0.12];
    [b setTitleColor:(on ? [UIColor colorWithWhite:0.08 alpha:1.0] : [UIColor colorWithWhite:1.0 alpha:0.85]) forState:UIControlStateNormal];
}

- (void)aw_refreshWidgetButtons {
    [self aw_styleToggle:_batteryBtn on:_wb];
    [self aw_styleToggle:_calendarBtn on:_wc];
    [self aw_styleToggle:_weatherBtn on:_ww];
}

#pragma mark 动作

- (void)aw_fontTapped:(UIButton *)sender {
    NSArray *fonts = [AWTheme fontChoices];
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)fonts.count) return;
    _theme.fontName = [[fonts objectAtIndex:(NSUInteger)idx] objectForKey:@"name"];
    [self aw_refreshSelection];
    if ([self.delegate respondsToSelector:@selector(editorSheetThemeChanged:animated:)]) {
        [self.delegate editorSheetThemeChanged:_theme animated:NO];
    }
}

- (void)aw_colorTapped:(UIButton *)sender {
    NSArray *colors = [AWTheme colorChoices];
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)colors.count) return;
    _theme.colorHex = [[colors objectAtIndex:(NSUInteger)idx] objectForKey:@"hex"];
    [self aw_refreshSelection];
    if ([self.delegate respondsToSelector:@selector(editorSheetThemeChanged:animated:)]) {
        [self.delegate editorSheetThemeChanged:_theme animated:NO];
    }
}

- (void)aw_sizeChanged:(UISlider *)sender {
    _theme.scale = (CGFloat)sender.value;
    if ([self.delegate respondsToSelector:@selector(editorSheetThemeChanged:animated:)]) {
        [self.delegate editorSheetThemeChanged:_theme animated:NO];
    }
}

- (void)aw_offsetChanged:(UISlider *)sender {
    _theme.offsetY = (CGFloat)sender.value;
    if ([self.delegate respondsToSelector:@selector(editorSheetThemeChanged:animated:)]) {
        [self.delegate editorSheetThemeChanged:_theme animated:NO];
    }
}

- (void)aw_dimChanged:(UISlider *)sender {
    _theme.dim = (CGFloat)sender.value;
    if ([self.delegate respondsToSelector:@selector(editorSheetThemeChanged:animated:)]) {
        [self.delegate editorSheetThemeChanged:_theme animated:NO];
    }
}

- (void)aw_dateChanged:(UISegmentedControl *)sender {
    _theme.dateStyle = sender.selectedSegmentIndex;
    if ([self.delegate respondsToSelector:@selector(editorSheetThemeChanged:animated:)]) {
        [self.delegate editorSheetThemeChanged:_theme animated:NO];
    }
}

- (void)aw_depthChanged:(UISwitch *)sender {
    if (!_theme.depthAvailable) {
        sender.on = NO;
        return;
    }
    _theme.depth = sender.isOn;
    if ([self.delegate respondsToSelector:@selector(editorSheetThemeChanged:animated:)]) {
        [self.delegate editorSheetThemeChanged:_theme animated:YES];
    }
}

- (void)aw_widgetTapped:(UIButton *)sender {
    NSInteger idx = sender.tag;
    if (idx == 0) { _wb = !_wb; AWPrefSetBool(@"WidgetBattery", _wb); }
    else if (idx == 1) { _wc = !_wc; AWPrefSetBool(@"WidgetCalendar", _wc); }
    else if (idx == 2) { _ww = !_ww; AWPrefSetBool(@"WidgetWeather", _ww); }
    [self aw_refreshWidgetButtons];
    if ([self.delegate respondsToSelector:@selector(editorSheetWidgetsChanged)]) {
        [self.delegate editorSheetWidgetsChanged];
    }
}

- (void)aw_doneTapped {
    if ([self.delegate respondsToSelector:@selector(editorSheetDidTapDone)]) {
        [self.delegate editorSheetDidTapDone];
    }
}

@end
