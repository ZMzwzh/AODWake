#import "AWGalleryViewController.h"
#import <QuartzCore/QuartzCore.h>
#import "AWLockContentView.h"
#import "AWWallpaperStore.h"
#import "AWLockScreenPresenter.h"
#import "AWEditorSheetView.h"
#import "AWSettingsSheetView.h"
#import "AWPhotoPickerController.h"
#import "AWWeather.h"
#import "AWPrefs.h"

static UIWindow *sGalleryWindow = nil;
static AWGalleryViewController *sGalleryVC = nil;
static UIWindow *sPreviousKeyWindow = nil;

@interface AWGalleryViewController () <UIScrollViewDelegate, AWEditorSheetDelegate, AWSettingsSheetDelegate, AWPhotoPickerDelegate>
@end

@implementation AWGalleryViewController {
    UIView *_topBar;
    UILabel *_titleLabel;
    UIButton *_doneButton;

    UIScrollView *_scrollView;
    NSMutableArray *_pages;
    NSMutableArray *_cardContents;
    UILabel *_emptyLabel;

    UIView *_bottomBar;
    UIButton *_addButton;
    UIButton *_editButton;
    UIButton *_deleteButton;

    UIView *_sheetBackdrop;
    AWEditorSheetView *_sheet;
    UIView *_settingsBackdrop;
    AWSettingsSheetView *_settingsSheet;
    UIButton *_settingsButton;

    UIView *_hudBox;
    UIActivityIndicatorView *_hudSpinner;
    UILabel *_hudLabel;
    UILabel *_toastLabel;

    NSTimer *_clockTimer;
    NSDateFormatter *_timeFmt;

    CGFloat _cardW;
    CGFloat _cardH;
    CGFloat _cardGap;
    CGFloat _pageW;
    CGFloat _sideInset;
    CGFloat _cardTop;

    NSInteger _selectedIndex;
    NSInteger _tick;
    BOOL _busy;
}

#pragma mark - 生命周期

+ (BOOL)isPresented {
    return sGalleryWindow != nil;
}

+ (void)presentGallery {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self presentGallery]; });
        return;
    }
    if (sGalleryWindow) return;
    UIWindow *window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    window.windowLevel = UIWindowLevelAlert + 50.0;
    window.backgroundColor = [UIColor blackColor];
    AWGalleryViewController *vc = [[AWGalleryViewController alloc] init];
    window.rootViewController = vc;
    UIApplication *app = [UIApplication sharedApplication];
    sPreviousKeyWindow = app.keyWindow;
    sGalleryWindow = window;
    sGalleryVC = vc;
    app.idleTimerDisabled = YES;
    [window makeKeyAndVisible];
    AWLog(@"gallery presented");
}

+ (void)dismissGalleryAnimated:(BOOL)animated {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self dismissGalleryAnimated:animated]; });
        return;
    }
    AWGalleryViewController *vc = sGalleryVC;
    UIWindow *win = sGalleryWindow;
    if (!vc || !win) return;
    sGalleryVC = nil;
    [vc aw_stopTimer];
    UIWindow *prev = sPreviousKeyWindow;
    sPreviousKeyWindow = nil;
    void (^finish)(BOOL) = ^(BOOL finished) {
        vc.view.transform = CGAffineTransformIdentity;
        vc.view.alpha = 1.0;
        win.hidden = YES;
        sGalleryWindow = nil;
        if (prev && prev.window) [prev makeKeyWindow];
        [UIApplication sharedApplication].idleTimerDisabled = NO;
        [[AWLockScreenPresenter sharedPresenter] refreshFromStoreAnimated:YES];
    };
    if (animated) {
        [UIView animateWithDuration:0.28
                              delay:0.0
                            options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionAllowUserInteraction
                         animations:^{
                             vc.view.transform = CGAffineTransformMakeScale(0.94, 0.94);
                             vc.view.alpha = 0.0;
                         }
                         completion:finish];
    } else {
        finish(YES);
    }
}

- (void)aw_stopTimer {
    [_clockTimer invalidate];
    _clockTimer = nil;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.035 green:0.035 blue:0.048 alpha:0.985];

    _pages = [NSMutableArray array];
    _cardContents = [NSMutableArray array];
    _selectedIndex = 0;

    _timeFmt = [[NSDateFormatter alloc] init];
    _timeFmt.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    _timeFmt.dateFormat = AWTimeFormatString();

    [self aw_computeMetrics];
    [self aw_buildTopBar];
    [self aw_buildScrollView];
    [self aw_buildBottomBar];
    [self rebuildCards];
    _scrollView.hidden = YES;     // v5.7：不再展示壁纸卡片
    _addButton.hidden = YES;
    _deleteButton.hidden = YES;
    _emptyLabel.hidden = NO;

    NSInteger cur = [[AWWallpaperStore sharedStore] currentIndex];
    if (cur >= 0 && cur < (NSInteger)_pages.count) {
        _selectedIndex = cur;
    }
    [self aw_scrollToIndex:_selectedIndex animated:NO];
    [self aw_updateDeleteButton];
    [self aw_updateCaptions];

    _clockTimer = [NSTimer timerWithTimeInterval:1.0 target:self selector:@selector(aw_refreshCardTexts) userInfo:nil repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:_clockTimer forMode:NSRunLoopCommonModes];
    [[AWWeather sharedWeather] refreshIfNeeded];
}

#pragma mark - 尺寸

- (void)aw_computeMetrics {
    CGRect b = self.view.bounds;
    CGFloat W = b.size.width;
    CGFloat H = b.size.height;
    if (W < 10.0) W = 375.0;
    if (H < 10.0) H = 667.0;
    _cardW = MIN(272.0, W - 96.0);
    _cardH = floor(_cardW * H / W);
    _cardGap = 20.0;
    _pageW = _cardW + _cardGap;
    _sideInset = floor((W - _pageW) * 0.5);
    _cardTop = 76.0;
    CGFloat maxH = H - 78.0 - 42.0 - _cardTop;
    if (_cardH > maxH) _cardH = maxH;
}

- (NSString *)aw_clockString {
    return [_timeFmt stringFromDate:[NSDate date]];
}

#pragma mark - 顶栏 / 底栏

- (void)aw_buildTopBar {
    CGFloat W = self.view.bounds.size.width;
    _topBar = [[UIView alloc] initWithFrame:CGRectMake(0, 20.0, W, 50.0)];
    _topBar.backgroundColor = [UIColor clearColor];
    [self.view addSubview:_topBar];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 13.0, W, 22.0)];
    _titleLabel.text = @"锁屏时钟";
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    [_topBar addSubview:_titleLabel];

    _doneButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _doneButton.frame = CGRectMake(W - 76.0, 7.0, 64.0, 36.0);
    [_doneButton setTitle:@"完成" forState:UIControlStateNormal];
    [_doneButton setTitleColor:[UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1.0] forState:UIControlStateNormal];
    _doneButton.titleLabel.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    [_doneButton addTarget:self action:@selector(aw_doneTapped) forControlEvents:UIControlEventTouchUpInside];
    [_topBar addSubview:_doneButton];

    _settingsButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _settingsButton.frame = CGRectMake(12.0, 7.0, 64.0, 36.0);
    [_settingsButton setTitle:@"设置" forState:UIControlStateNormal];
    [_settingsButton setTitleColor:[UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1.0] forState:UIControlStateNormal];
    _settingsButton.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    [_settingsButton addTarget:self action:@selector(aw_settingsTapped) forControlEvents:UIControlEventTouchUpInside];
    [_topBar addSubview:_settingsButton];
}

- (void)aw_styleBarButton:(UIButton *)b color:(UIColor *)color {
    b.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.13];
    b.layer.cornerRadius = 23.0;
    b.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    [b setTitleColor:color forState:UIControlStateNormal];
}

- (void)aw_buildBottomBar {
    CGFloat W = self.view.bounds.size.width;
    CGFloat H = self.view.bounds.size.height;
    _bottomBar = [[UIView alloc] initWithFrame:CGRectMake(0, H - 76.0, W, 70.0)];
    _bottomBar.backgroundColor = [UIColor clearColor];
    [self.view addSubview:_bottomBar];

    CGFloat pad = 12.0;
    CGFloat gap = 8.0;
    CGFloat bw = floor((W - pad * 2.0 - gap * 2.0) / 3.0);
    CGFloat by = 8.0;
    CGFloat bh = 46.0;

    _addButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _addButton.frame = CGRectMake(pad, by, bw, bh);
    [_addButton setTitle:@"＋ 新增壁纸" forState:UIControlStateNormal];
    [self aw_styleBarButton:_addButton color:[UIColor whiteColor]];
    [_addButton addTarget:self action:@selector(aw_addTapped) forControlEvents:UIControlEventTouchUpInside];
    [_bottomBar addSubview:_addButton];

    _editButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _editButton.frame = CGRectMake(pad, by, W - pad * 2.0, bh);   // v5.7：壁纸功能移除，只保留「自定时钟」整行按钮
    [_editButton setTitle:@"自定时钟（字体 · 大小 · 颜色 · 日期）" forState:UIControlStateNormal];
    [self aw_styleBarButton:_editButton color:[UIColor whiteColor]];
    [_editButton addTarget:self action:@selector(aw_editTapped) forControlEvents:UIControlEventTouchUpInside];
    [_bottomBar addSubview:_editButton];

    _deleteButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _deleteButton.frame = CGRectMake(pad + (bw + gap) * 2.0, by, bw, bh);
    [_deleteButton setTitle:@"删除" forState:UIControlStateNormal];
    [self aw_styleBarButton:_deleteButton color:[UIColor colorWithRed:1.0 green:0.27 blue:0.23 alpha:1.0]];
    [_deleteButton addTarget:self action:@selector(aw_deleteTapped) forControlEvents:UIControlEventTouchUpInside];
    [_bottomBar addSubview:_deleteButton];
}

- (void)aw_buildScrollView {
    _scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(_sideInset, _cardTop, _pageW, _cardH + 30.0)];
    _scrollView.pagingEnabled = YES;
    _scrollView.showsHorizontalScrollIndicator = NO;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.clipsToBounds = NO;
    _scrollView.backgroundColor = [UIColor clearColor];
    _scrollView.decelerationRate = UIScrollViewDecelerationRateFast;
    _scrollView.delegate = self;
    if (@available(iOS 11.0, *)) {
        _scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    }
    [self.view addSubview:_scrollView];

    CGFloat W = self.view.bounds.size.width;
    _emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(32.0, _cardTop + 90.0, W - 64.0, 110.0)];
    _emptyLabel.numberOfLines = 0;
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.55];
    _emptyLabel.font = [UIFont systemFontOfSize:15.0];
    _emptyLabel.text = @"壁纸功能已移除，锁屏背景使用系统壁纸\n\n点下方「自定时钟」可调整字体、大小、颜色、位置与日期样式\n左上角「设置」可开关 Dock、电池外观、iOS 27 动画等功能";
    [self.view addSubview:_emptyLabel];
}

#pragma mark - 卡片

- (void)aw_configureCard:(AWLockContentView *)card theme:(AWTheme *)theme {
    if (!card || !theme) return;
    // v5.7：壁纸功能移除，卡片只用于预览时钟样式，不加载任何壁纸/景深图片
    [card applyTheme:theme wallpaper:nil depth:nil animated:NO];
    [card setTimeText:[self aw_clockString]
              dateText:AWDateTextForStyle(theme.dateStyle, [NSDate date])
            dateHidden:(theme.dateStyle == 2)];
    [card setCalendarText:AWShortDateText([NSDate date])];
    [self aw_updateCardWidgets:card];
}

- (void)aw_updateCardWidgets:(AWLockContentView *)card {
    if (!card) return;
    [card setWidgetVisibilityBattery:AWPrefBool(@"WidgetBattery", YES)
                            calendar:AWPrefBool(@"WidgetCalendar", YES)
                             weather:AWPrefBool(@"WidgetWeather", YES)];
    AWEnsureBatteryMonitoring();
    float lvl = AWBatteryLevel();
    NSInteger percent = (lvl < 0.0f) ? -1 : (NSInteger)lroundf(lvl * 100.0f);
    [card setBatteryPercent:percent charging:AWIsCharging()];
    [card setWeatherText:[[AWWeather sharedWeather] widgetText]];
}

- (void)aw_updateAllCardsWidgets {
    for (AWLockContentView *card in _cardContents) {
        [self aw_updateCardWidgets:card];
    }
}

- (void)rebuildCards {
    for (UIView *p in _pages) {
        [p removeFromSuperview];
    }
    [_pages removeAllObjects];
    [_cardContents removeAllObjects];

    NSArray *themes = [[AWWallpaperStore sharedStore] themes];
    NSUInteger n = themes.count;
    CGFloat pw = _pageW, ch = _cardH, cw = _cardW, gap = _cardGap;

    for (NSUInteger i = 0; i < n; i++) {
        AWTheme *t = [themes objectAtIndex:i];
        UIView *page = [[UIView alloc] initWithFrame:CGRectMake((CGFloat)i * pw, 0.0, pw, ch + 30.0)];
        page.backgroundColor = [UIColor clearColor];
        page.tag = (NSInteger)i;

        AWLockContentView *card = [[AWLockContentView alloc] initWithFrame:CGRectMake(gap * 0.5, 0.0, cw, ch)];
        card.backgroundColor = [UIColor colorWithWhite:0.13 alpha:1.0];
        card.layer.cornerRadius = 22.0;
        card.clipsToBounds = YES;
        card.tag = (NSInteger)i;
        [self aw_configureCard:card theme:t];
        [page addSubview:card];

        UILabel *cap = [[UILabel alloc] initWithFrame:CGRectMake(0.0, ch + 8.0, pw, 18.0)];
        cap.tag = 9001;
        cap.textAlignment = NSTextAlignmentCenter;
        cap.textColor = [UIColor colorWithWhite:1.0 alpha:0.45];
        cap.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
        cap.text = [NSString stringWithFormat:@"壁纸 %ld", (long)(i + 1)];
        [page addSubview:cap];

        [_scrollView addSubview:page];
        [_pages addObject:page];
        [_cardContents addObject:card];
    }
    _scrollView.contentSize = CGSizeMake(pw * (CGFloat)MAX(n, (NSUInteger)1), ch + 30.0);
    _emptyLabel.hidden = NO;   // v5.7：壁纸卡片隐藏，说明文字常显
    [self aw_updateCaptions];
}

- (AWLockContentView *)aw_cardAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)_cardContents.count) return nil;
    return [_cardContents objectAtIndex:(NSUInteger)index];
}

- (void)aw_updateCaptions {
    for (NSUInteger i = 0; i < _pages.count; i++) {
        UIView *page = [_pages objectAtIndex:i];
        UILabel *cap = (UILabel *)[page viewWithTag:9001];
        if (!cap) continue;
        BOOL sel = ((NSInteger)i == _selectedIndex);
        cap.text = sel ? [NSString stringWithFormat:@"壁纸 %ld · 当前", (long)(i + 1)]
                       : [NSString stringWithFormat:@"壁纸 %ld", (long)(i + 1)];
        cap.textColor = [UIColor colorWithWhite:1.0 alpha:(sel ? 0.9 : 0.42)];
    }
}

- (void)aw_updateDeleteButton {
    NSInteger cnt = [[AWWallpaperStore sharedStore] count];
    BOOL on = (cnt > 0);
    _deleteButton.enabled = on;
    _deleteButton.alpha = on ? 1.0 : 0.35;
    _editButton.enabled = on;
    _editButton.alpha = on ? 1.0 : 0.35;
}

- (void)aw_selectIndex:(NSInteger)idx {
    NSInteger cnt = (NSInteger)_pages.count;
    if (cnt <= 0) return;
    if (idx < 0) idx = 0;
    if (idx >= cnt) idx = cnt - 1;
    _selectedIndex = idx;
    [[AWWallpaperStore sharedStore] selectIndex:idx];
    [self aw_updateDeleteButton];
    [self aw_updateCaptions];
}

- (void)aw_scrollToIndex:(NSInteger)idx animated:(BOOL)animated {
    if (idx < 0 || idx >= (NSInteger)_pages.count) return;
    CGPoint off = CGPointMake((CGFloat)idx * _pageW, 0.0);
    [_scrollView setContentOffset:off animated:animated];
    if (!animated) [self scrollViewDidScroll:_scrollView];
}

#pragma mark - 定时刷新卡片文字

- (void)aw_refreshCardTexts {
    _tick++;
    if (AWPrefBool(@"SmoothMode", NO) && (_tick % 2) == 1) return;
    NSDate *now = [NSDate date];
    NSString *clock = [_timeFmt stringFromDate:now];
    NSString *shortDate = AWShortDateText(now);
    for (NSUInteger i = 0; i < _cardContents.count; i++) {
        AWLockContentView *card = [_cardContents objectAtIndex:i];
        AWTheme *t = card.theme;
        if (!t) continue;
        [card setTimeText:clock dateText:AWDateTextForStyle(t.dateStyle, now) dateHidden:(t.dateStyle == 2)];
        [card setCalendarText:shortDate];
    }
    if ((_tick % 5) == 0) {
        [self aw_updateAllCardsWidgets];
        [[AWWeather sharedWeather] refreshIfNeeded];
    }
}

#pragma mark - UIScrollViewDelegate

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    CGFloat center = scrollView.contentOffset.x + scrollView.bounds.size.width * 0.5;
    for (UIView *page in _pages) {
        CGFloat d = fabs(page.center.x - center) / _pageW;
        if (d > 1.0) d = 1.0;
        CGFloat sc = 1.0 - 0.06 * d;
        page.transform = CGAffineTransformMakeScale(sc, sc);
        page.alpha = 1.0 - 0.38 * d;
    }
}

- (void)aw_handleScrollSettled {
    if (_pages.count == 0) return;
    NSInteger idx = (NSInteger)lround(_scrollView.contentOffset.x / _pageW);
    if (idx < 0) idx = 0;
    if (idx >= (NSInteger)_pages.count) idx = (NSInteger)_pages.count - 1;
    if (idx != _selectedIndex) {
        [self aw_selectIndex:idx];
    }
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView {
    [self aw_handleScrollSettled];
}

- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)scrollView {
    [self aw_handleScrollSettled];
}

#pragma mark - 按钮动作

- (void)aw_doneTapped {
    if (_sheet) [self aw_hideEditorSheet];
    if (_settingsSheet) [self aw_hideSettingsSheet];
    [[AWWallpaperStore sharedStore] saveNow];
    [AWGalleryViewController dismissGalleryAnimated:YES];
}

- (void)aw_addTapped {
    if (_busy || _settingsSheet) return;
    if (_sheet) {
        [self aw_hideEditorSheet];
    }
    AWPhotoPickerController *p = [[AWPhotoPickerController alloc] init];
    p.delegate = self;
    p.modalPresentationStyle = UIModalPresentationFullScreen;
    p.modalTransitionStyle = UIModalTransitionStyleCoverVertical;
    [self presentViewController:p animated:YES completion:nil];
}

- (void)aw_editTapped {
    if (_busy || _sheet || _settingsSheet) return;
    // v5.7：没有壁纸也能编辑时钟样式（自动创建一个只存样式的主题）
    AWTheme *t = [[AWWallpaperStore sharedStore] ensureStyleTheme];
    if (!t) return;
    [self aw_showEditorSheetForTheme:t];
}

- (void)aw_deleteTapped {
    if (_busy) return;
    NSInteger cnt = [[AWWallpaperStore sharedStore] count];
    if (cnt <= 0) return;
    if (_sheet || _settingsSheet) return;
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"删除这张壁纸？"
                                                               message:@"删除后无法恢复。"
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [weakSelf aw_performDelete];
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)aw_performDelete {
    NSInteger idx = _selectedIndex;
    if (![[AWWallpaperStore sharedStore] removeIndex:idx]) return;
    NSInteger cnt = [[AWWallpaperStore sharedStore] count];
    [self rebuildCards];
    if (cnt <= 0) {
        _selectedIndex = 0;
        [self aw_updateDeleteButton];
        [self aw_updateCaptions];
        [[AWLockScreenPresenter sharedPresenter] refreshFromStoreAnimated:YES];
        [self aw_toast:@"已删除，锁屏恢复系统原生外观"];
        return;
    }
    NSInteger newIdx = MIN(idx, cnt - 1);
    [self aw_scrollToIndex:newIdx animated:NO];
    [self aw_selectIndex:newIdx];
    [[AWLockScreenPresenter sharedPresenter] refreshFromStoreAnimated:YES];
    [self aw_toast:@"已删除"];
}

#pragma mark - 自定面板

- (void)aw_showEditorSheetForTheme:(AWTheme *)theme {
    if (_sheet) return;
    CGFloat W = self.view.bounds.size.width;
    CGFloat H = self.view.bounds.size.height;
    CGFloat sheetH = [AWEditorSheetView preferredHeight];
    if (sheetH > H - 80.0) sheetH = H - 80.0;

    _sheetBackdrop = [[UIView alloc] initWithFrame:self.view.bounds];
    _sheetBackdrop.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
    _sheetBackdrop.alpha = 0.0;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(aw_sheetBackdropTapped)];
    [_sheetBackdrop addGestureRecognizer:tap];
    [self.view addSubview:_sheetBackdrop];

    AWEditorSheetView *sheet = [[AWEditorSheetView alloc] initWithTheme:theme width:W];
    sheet.delegate = self;
    sheet.frame = CGRectMake(0.0, H, W, sheetH);
    [self.view addSubview:sheet];
    _sheet = sheet;
    _scrollView.scrollEnabled = NO;

    [UIView animateWithDuration:0.32
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self->_sheetBackdrop.alpha = 1.0;
                         sheet.frame = CGRectMake(0.0, H - sheetH, W, sheetH);
                     }
                     completion:nil];
}

- (void)aw_hideEditorSheet {
    AWEditorSheetView *sheet = _sheet;
    UIView *bd = _sheetBackdrop;
    if (!sheet) return;
    _sheet = nil;
    _sheetBackdrop = nil;
    CGFloat W = sheet.bounds.size.width;
    CGFloat sheetH = sheet.bounds.size.height;
    CGFloat H = self.view.bounds.size.height;
    [UIView animateWithDuration:0.26
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         sheet.frame = CGRectMake(0.0, H, W, sheetH);
                         bd.alpha = 0.0;
                     }
                     completion:^(BOOL finished) {
                         [sheet removeFromSuperview];
                         [bd removeFromSuperview];
                     }];
    _scrollView.scrollEnabled = YES;
    [[AWWallpaperStore sharedStore] saveNow];
    [[AWLockScreenPresenter sharedPresenter] refreshFromStoreAnimated:YES];
}

- (void)aw_sheetBackdropTapped {
    [self aw_hideEditorSheet];
}

#pragma mark - AWEditorSheetDelegate

- (void)editorSheetThemeChanged:(AWTheme *)theme animated:(BOOL)animated {
    AWLockContentView *card = [self aw_cardAtIndex:_selectedIndex];
    if (card) {
        [card applyThemeStyle:theme animated:animated];
        [card setTimeText:[self aw_clockString]
                  dateText:AWDateTextForStyle(theme.dateStyle, [NSDate date])
                dateHidden:(theme.dateStyle == 2)];
    }
    [[AWWallpaperStore sharedStore] noteThemeEdited];
}

- (void)editorSheetWidgetsChanged {
    [self aw_updateAllCardsWidgets];
    [[AWLockScreenPresenter sharedPresenter] refreshWidgets];
}

- (void)editorSheetDidTapDone {
    [self aw_hideEditorSheet];
}

#pragma mark - AWPhotoPickerDelegate

- (void)photoPicker:(AWPhotoPickerController *)picker didPickImage:(UIImage *)image {
    __weak typeof(self) weakSelf = self;
    [self dismissViewControllerAnimated:YES completion:^{
        AWGalleryViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        [strongSelf aw_beginBusyWithText:@"正在生成壁纸…"];
        [[AWWallpaperStore sharedStore] addWallpaperWithImage:image completion:^(NSInteger newIndex) {
            [strongSelf aw_endBusy];
            if (newIndex < 0) {
                [strongSelf aw_toast:@"添加失败：无法处理这张图片"];
                return;
            }
            [strongSelf rebuildCards];
            NSInteger idx = newIndex;
            if (idx < 0 || idx >= (NSInteger)strongSelf->_pages.count) idx = (NSInteger)strongSelf->_pages.count - 1;
            [strongSelf aw_selectIndex:idx];
            [strongSelf aw_scrollToIndex:idx animated:NO];
            [strongSelf aw_toast:@"已添加新壁纸"];
            [[AWLockScreenPresenter sharedPresenter] refreshFromStoreAnimated:YES];
        }];
    }];
}

- (void)photoPickerDidCancel:(AWPhotoPickerController *)picker {
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - 设置面板（无需 PreferenceLoader）

- (void)aw_settingsTapped {
    if (_busy || _sheet || _settingsSheet) return;
    [self aw_showSettingsSheet];
}

- (void)aw_showSettingsSheet {
    CGFloat W = self.view.bounds.size.width;
    CGFloat H = self.view.bounds.size.height;
    CGFloat sheetH = [AWSettingsSheetView preferredHeight];
    if (sheetH > H - 80.0) sheetH = H - 80.0;

    _settingsBackdrop = [[UIView alloc] initWithFrame:self.view.bounds];
    _settingsBackdrop.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
    _settingsBackdrop.alpha = 0.0;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(aw_settingsBackdropTapped)];
    [_settingsBackdrop addGestureRecognizer:tap];
    [self.view addSubview:_settingsBackdrop];

    AWSettingsSheetView *sheet = [[AWSettingsSheetView alloc] initWithWidth:W];
    sheet.delegate = self;
    sheet.frame = CGRectMake(0.0, H, W, sheetH);
    [self.view addSubview:sheet];
    _settingsSheet = sheet;
    _scrollView.scrollEnabled = NO;

    [UIView animateWithDuration:0.32
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self->_settingsBackdrop.alpha = 1.0;
                         sheet.frame = CGRectMake(0.0, H - sheetH, W, sheetH);
                     }
                     completion:nil];
}

- (void)aw_hideSettingsSheet {
    AWSettingsSheetView *sheet = _settingsSheet;
    UIView *bd = _settingsBackdrop;
    if (!sheet) return;
    _settingsSheet = nil;
    _settingsBackdrop = nil;
    CGFloat W = sheet.bounds.size.width;
    CGFloat sheetH = sheet.bounds.size.height;
    CGFloat H = self.view.bounds.size.height;
    [UIView animateWithDuration:0.26
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseIn | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         sheet.frame = CGRectMake(0.0, H, W, sheetH);
                         bd.alpha = 0.0;
                     }
                     completion:^(BOOL finished) {
                         [sheet removeFromSuperview];
                         [bd removeFromSuperview];
                     }];
    _scrollView.scrollEnabled = YES;
    [[AWWallpaperStore sharedStore] saveNow];
    [self aw_updateAllCardsWidgets];
    [[AWLockScreenPresenter sharedPresenter] refreshWidgets];
}

- (void)aw_settingsBackdropTapped {
    [self aw_hideSettingsSheet];
}

#pragma mark - AWSettingsSheetDelegate

- (void)settingsSheetDidChange {
    [self aw_updateAllCardsWidgets];
    [[AWLockScreenPresenter sharedPresenter] refreshWidgets];
}

- (void)settingsSheetDidTapRepairStore {
    AWRepairAppStore();
    [self aw_toast:@"已清理 App Store 缓存并重启服务，请重新打开 App Store"];
}

- (void)settingsSheetDidTapLoginFix {
    // 登录时先关掉版本伪装：App Store 以为自己是 iOS 18 时，登录流程可能卡在密码后无响应
    AWPrefSetBool(@"StoreSpoofEnabled", NO);
    AWRepairAppStore();
    [self aw_toast:@"已关闭版本伪装并修复；请在 App Store 重新登录，成功后可再开启伪装"];
}

- (void)settingsSheetDidTapRespring {
    AWKillProcess("SpringBoard");
}

- (void)settingsSheetDidTapDone {
    [self aw_hideSettingsSheet];
}

#pragma mark - HUD / Toast

- (void)aw_beginBusyWithText:(NSString *)text {
    if (_busy) return;
    _busy = YES;
    if (!_hudBox) {
        _hudBox = [[UIView alloc] initWithFrame:CGRectMake(0.0, 0.0, 176.0, 96.0)];
        _hudBox.backgroundColor = [UIColor colorWithWhite:0.10 alpha:0.94];
        _hudBox.layer.cornerRadius = 16.0;
        _hudBox.layer.masksToBounds = YES;
        _hudSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
        _hudSpinner.frame = CGRectMake((176.0 - 37.0) * 0.5, 14.0, 37.0, 37.0);
        [_hudBox addSubview:_hudSpinner];
        _hudLabel = [[UILabel alloc] initWithFrame:CGRectMake(8.0, 58.0, 160.0, 28.0)];
        _hudLabel.textAlignment = NSTextAlignmentCenter;
        _hudLabel.textColor = [UIColor whiteColor];
        _hudLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
        [_hudBox addSubview:_hudLabel];
    }
    _hudLabel.text = text;
    _hudBox.center = CGPointMake(self.view.bounds.size.width * 0.5, self.view.bounds.size.height * 0.42);
    [_hudSpinner startAnimating];
    [self.view addSubview:_hudBox];
    [self.view bringSubviewToFront:_hudBox];
}

- (void)aw_endBusy {
    _busy = NO;
    [_hudSpinner stopAnimating];
    [_hudBox removeFromSuperview];
}

- (void)aw_toast:(NSString *)text {
    if (text.length == 0) return;
    if (!_toastLabel) {
        _toastLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _toastLabel.textAlignment = NSTextAlignmentCenter;
        _toastLabel.textColor = [UIColor whiteColor];
        _toastLabel.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.96];
        _toastLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightMedium];
        _toastLabel.layer.cornerRadius = 17.0;
        _toastLabel.layer.masksToBounds = YES;
        _toastLabel.numberOfLines = 1;
    }
    [_toastLabel.layer removeAllAnimations];
    _toastLabel.text = text;
    CGFloat W = self.view.bounds.size.width;
    CGFloat H = self.view.bounds.size.height;
    CGSize sz = [text sizeWithAttributes:@{ NSFontAttributeName: _toastLabel.font }];
    CGFloat w = MIN(W - 48.0, ceil(sz.width) + 34.0);
    _toastLabel.frame = CGRectMake((W - w) * 0.5, H - 132.0, w, 34.0);
    _toastLabel.alpha = 1.0;
    [self.view addSubview:_toastLabel];
    [self.view bringSubviewToFront:_toastLabel];
    [UIView animateWithDuration:0.3
                          delay:1.7
                        options:UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         self->_toastLabel.alpha = 0.0;
                     }
                     completion:^(BOOL finished) {
                         [self->_toastLabel removeFromSuperview];
                     }];
}

@end
