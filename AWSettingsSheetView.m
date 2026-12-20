#import "AWSettingsSheetView.h"
#import <QuartzCore/QuartzCore.h>
#import "AWPrefs.h"

static UIColor *AWSettingsAccent(void) {
    return [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1.0];
}

@implementation AWSettingsSheetView {
    CGFloat _width;
    UIScrollView *_scroll;
    UIView *_content;
    NSMutableArray *_switchKeys;
}

+ (CGFloat)preferredHeight {
    return 620.0;
}

- (instancetype)initWithWidth:(CGFloat)width {
    self = [super initWithFrame:CGRectMake(0, 0, width, [AWSettingsSheetView preferredHeight])];
    if (self) {
        _width = width;
        _switchKeys = [NSMutableArray array];
        self.backgroundColor = [UIColor colorWithRed:0.105 green:0.105 blue:0.118 alpha:0.985];
        self.layer.cornerRadius = 18.0;
        self.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
        self.layer.masksToBounds = YES;

        UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(0, 13.0, width, 22.0)];
        title.text = @"设置";
        title.textAlignment = NSTextAlignmentCenter;
        title.textColor = [UIColor whiteColor];
        title.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
        [self addSubview:title];

        UIButton *done = [UIButton buttonWithType:UIButtonTypeSystem];
        done.frame = CGRectMake(width - 72.0, 6.0, 60.0, 36.0);
        [done setTitle:@"完成" forState:UIControlStateNormal];
        [done setTitleColor:AWSettingsAccent() forState:UIControlStateNormal];
        done.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
        [done addTarget:self action:@selector(aw_doneTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:done];

        UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 45.0, width, 0.5)];
        line.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
        [self addSubview:line];

        _scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 46.0, width, self.bounds.size.height - 46.0)];
        _scroll.showsVerticalScrollIndicator = NO;
        _scroll.alwaysBounceVertical = YES;
        [self addSubview:_scroll];
        _content = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, self.bounds.size.height)];
        [_scroll addSubview:_content];

        [self aw_build];
    }
    return self;
}

- (void)aw_section:(NSString *)text y:(CGFloat)y {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 36.0, 16.0)];
    l.text = text;
    l.textColor = [UIColor colorWithWhite:1.0 alpha:0.45];
    l.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    [_content addSubview:l];
}

- (UISwitch *)aw_switchRow:(NSString *)title key:(NSString *)key def:(BOOL)def y:(CGFloat)y {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 90.0, 36.0)];
    l.text = title;
    l.textColor = [UIColor whiteColor];
    l.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightRegular];
    [_content addSubview:l];

    UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectMake(_width - 18.0 - 51.0, y + 2.0, 51.0, 31.0)];
    sw.onTintColor = [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:1.0];
    sw.on = AWPrefBool(key, def);
    [_switchKeys addObject:key];
    sw.tag = (NSInteger)_switchKeys.count - 1;
    [sw addTarget:self action:@selector(aw_switchChanged:) forControlEvents:UIControlEventValueChanged];
    [_content addSubview:sw];
    return sw;
}

- (void)aw_button:(NSString *)title y:(CGFloat)y color:(UIColor *)color action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(16.0, y, _width - 32.0, 42.0);
    b.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.13];
    b.layer.cornerRadius = 21.0;
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:color forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [_content addSubview:b];
}

- (void)aw_build {
    CGFloat y = 8.0;

    [self aw_section:@"锁屏" y:y];
    y += 20.0;
    [self aw_switchRow:@"启用锁屏壁纸与自定义时钟" key:@"LockOverlayEnabled" def:YES y:y];
    y += 40.0;
    [self aw_switchRow:@"长按锁屏打开壁纸图库" key:@"LongPressGallery" def:YES y:y];
    y += 46.0;

    [self aw_section:@"锁屏小组件" y:y];
    y += 20.0;
    [self aw_switchRow:@"电池小组件" key:@"WidgetBattery" def:YES y:y];
    y += 40.0;
    [self aw_switchRow:@"日历小组件" key:@"WidgetCalendar" def:YES y:y];
    y += 40.0;
    [self aw_switchRow:@"天气小组件" key:@"WidgetWeather" def:YES y:y];
    y += 46.0;

    // ---------- App Store ----------
    [self aw_section:@"App Store" y:y];
    y += 20.0;
    [self aw_switchRow:@"版本伪装（仅在 App Store 生效）" key:@"StoreSpoofEnabled" def:YES y:y];
    y += 42.0;

    UILabel *vl = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, 92.0, 32.0)];
    vl.text = @"伪装版本";
    vl.textColor = [UIColor whiteColor];
    vl.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightRegular];
    [_content addSubview:vl];

    NSString *cur = AWPrefString(@"StoreSpoofVersion", @"18.0");
    NSArray *versions = @[ @"16.7", @"17.5", @"18.0" ];
    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:versions];
    seg.frame = CGRectMake(108.0, y, _width - 108.0 - 16.0, 30.0);
    seg.selectedSegmentIndex = (NSInteger)[versions indexOfObject:cur];
    if (seg.selectedSegmentIndex == NSNotFound) seg.selectedSegmentIndex = 2;
    [seg addTarget:self action:@selector(aw_versionChanged:) forControlEvents:UIControlEventValueChanged];
    [_content addSubview:seg];
    y += 38.0;

    UILabel *note = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 36.0, 28.0)];
    note.numberOfLines = 0;
    note.text = @"只让 App Store / appstored 认为系统是新版本，不修改真实系统，其他 App 不受影响。";
    note.textColor = [UIColor colorWithWhite:1.0 alpha:0.45];
    note.font = [UIFont systemFontOfSize:11.0];
    [_content addSubview:note];
    y += 32.0;

    [self aw_button:@"一键修复 App Store（清缓存 + 重启服务）" y:y color:[UIColor whiteColor] action:@selector(aw_repairTapped)];
    y += 52.0;
    [self aw_button:@"登录修复模式（关闭伪装 + 清缓存，再登录）" y:y color:[UIColor whiteColor] action:@selector(aw_loginFixTapped)];
    y += 56.0;

    // ---------- 界面与性能 ----------
    [self aw_section:@"界面与性能" y:y];
    y += 20.0;
    [self aw_switchRow:@"iPad 风格大 Dock（底部，无阴影）" key:@"DockStyleEnabled" def:YES y:y];
    y += 40.0;
    [self aw_switchRow:@"桌面壁纸同步（实验，默认关）" key:@"HomeWallpaperEnabled" def:NO y:y];
    y += 40.0;
    [self aw_switchRow:@"横屏旋转（实验，默认关）" key:@"LandscapeEnabled" def:NO y:y];
    y += 40.0;
    [self aw_switchRow:@"微信 iPad 模式（有风控，建议小号）" key:@"WeChatPadMode" def:NO y:y];
    y += 36.0;
    UILabel *risk = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 36.0, 30.0)];
    risk.numberOfLines = 0;
    risk.text = @"微信对非官方 iPad 登录有风控，可能封号；开启后需重启微信，风险自担。";
    risk.textColor = [UIColor colorWithRed:1.0 green:0.62 blue:0.32 alpha:0.9];
    risk.font = [UIFont systemFontOfSize:11.0];
    [_content addSubview:risk];
    y += 34.0;
    [self aw_switchRow:@"流畅模式（降低动画与刷新）" key:@"SmoothMode" def:NO y:y];
    y += 40.0;
    [self aw_switchRow:@"iOS 27 风格弹性动画" key:@"IOS27AnimationsEnabled" def:YES y:y];
    y += 40.0;
    UILabel *animNote = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 36.0, 28.0)];
    animNote.numberOfLines = 0;
    animNote.text = @"默认开启。把 SpringBoard 常规 UIView 动画替换为 Liquid Glass 式 spring 弹性动画（应用/文件夹/控制中心等过渡更弹）；流畅模式开启时优先走流畅模式。";
    animNote.textColor = [UIColor colorWithWhite:1.0 alpha:0.45];
    animNote.font = [UIFont systemFontOfSize:11.0];
    [_content addSubview:animNote];
    y += 36.0;

    [self aw_switchRow:@"热门 App 优化（抖音/B站/QQ/微信/汽水音乐）" key:@"AppBoostEnabled" def:YES y:y];
    y += 46.0;

    // ---------- 图标 ----------
    [self aw_section:@"图标与状态栏" y:y];
    y += 20.0;
    [self aw_switchRow:@"iOS 27 图标引擎（无需 SnowBoard）" key:@"IconPackEnabled" def:YES y:y];
    y += 40.0;
    UILabel *iconNote = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 36.0, 28.0)];
    iconNote.numberOfLines = 0;
    iconNote.text = @"默认开启。插件自带图标引擎，直接在桌面叠加 iOS 27 风格官方图标（不依赖 SnowBoard，也不需要手动勾主题）。";
    iconNote.textColor = [UIColor colorWithWhite:1.0 alpha:0.45];
    iconNote.font = [UIFont systemFontOfSize:11.0];
    [_content addSubview:iconNote];
    y += 36.0;

    // ---------- 状态栏 ----------
    [self aw_section:@"状态栏" y:y];
    y += 20.0;
    [self aw_switchRow:@"iOS 16 风格图标（电池内显百分比）" key:@"StatusBarStyleEnabled" def:YES y:y];
    y += 40.0;
    UILabel *sbNote = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 36.0, 28.0)];
    sbNote.numberOfLines = 0;
    sbNote.text = @"默认开启。电池重绘为 iOS 16 圆角样式并在内部显示百分比（充电绿/低电量红/低电量模式黄）；信号条圆角化；Wi-Fi 保持原生。改动后注销 SpringBoard 生效。";
    sbNote.textColor = [UIColor colorWithWhite:1.0 alpha:0.45];
    sbNote.font = [UIFont systemFontOfSize:11.0];
    [_content addSubview:sbNote];
    y += 34.0;

    // ---------- 环境检查 ----------
    [self aw_section:@"环境检查" y:y];
    y += 20.0;
    UILabel *env = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 36.0, 146.0)];
    env.numberOfLines = 0;
    env.textColor = [UIColor colorWithWhite:1.0 alpha:0.62];
    env.font = [UIFont systemFontOfSize:11.5];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableString *envText = [NSMutableString string];
    NSArray *checks = @[
        @"/Library/MobileSubstrate/DynamicLibraries/AODWake.dylib",
        @"/Library/MobileSubstrate/DynamicLibraries/AODWakeStoreFix.dylib",
        @"/Library/MobileSubstrate/DynamicLibraries/AODWakeWeChatPad.dylib",
        @"/Library/MobileSubstrate/DynamicLibraries/AODWakeAppBoost.dylib",
        @"/Library/MobileSubstrate/DynamicLibraries/AODWakePrefsInject.dylib",
        @"/Library/PreferenceBundles/AODWakePrefs.bundle/AODWakePrefs",
        @"/Library/Themes/AODWake iOS27 Icons.theme/IconBundles",
        @"/Library/MobileSubstrate/DynamicLibraries/PreferenceLoader.dylib",
    ];
    NSArray *titles = @[
        @"AODWake 主插件",
        @"App Store 修复组件",
        @"微信 iPad 模式组件",
        @"热门 App 优化组件（抖音/B站/QQ/微信/汽水音乐）",
        @"设置入口注入（设置内直接出现 AODWake）",
        @"设置面板 AODWakePrefs.bundle",
        @"图标主题（24 个官方 App 图标）",
        @"PreferenceLoader（可选，非必需）",
    ];
    for (NSUInteger i = 0; i < checks.count && i < titles.count; i++) {
        BOOL exists = [fm fileExistsAtPath:[checks objectAtIndex:i]];
        [envText appendFormat:@"%@ %@\n", exists ? @"✓" : @"✗", [titles objectAtIndex:i]];
    }
    env.text = envText;
    [_content addSubview:env];
    y += 146.0;
    [self aw_button:@"重启设置 App（刷新插件列表）" y:y color:[UIColor whiteColor] action:@selector(aw_restartPrefsTapped)];
    y += 56.0;

    if (AWSafeBootActive()) {
        UILabel *sb = [[UILabel alloc] initWithFrame:CGRectMake(18.0, y, _width - 36.0, 44.0)];
        sb.numberOfLines = 0;
        sb.text = @"上次启动未稳定，已自动进入安全启动：状态栏 / iPad Dock / 横屏新功能暂时关闭（锁屏仍正常）。确认系统稳定后可点下面恢复。";
        sb.textColor = [UIColor colorWithRed:1.0 green:0.62 blue:0.32 alpha:0.95];
        sb.font = [UIFont systemFontOfSize:11.5];
        [_content addSubview:sb];
        y += 48.0;
        [self aw_button:@"关闭安全启动并注销（恢复全部功能）" y:y color:[UIColor colorWithRed:1.0 green:0.72 blue:0.30 alpha:1.0] action:@selector(aw_clearSafeBootTapped)];
        y += 56.0;
    }

    // ---------- 其他 ----------
    [self aw_section:@"其他" y:y];
    y += 20.0;
    [self aw_switchRow:@"输出诊断日志" key:@"DebugLog" def:NO y:y];
    y += 44.0;

    [self aw_button:@"注销 SpringBoard（重新加载插件）" y:y color:[UIColor colorWithRed:1.0 green:0.45 blue:0.40 alpha:1.0] action:@selector(aw_respringTapped)];
    y += 60.0;

    _content.frame = CGRectMake(0, 0, _width, y + 10.0);
    _scroll.contentSize = CGSizeMake(_width, y + 10.0);
}

#pragma mark 动作

- (void)aw_switchChanged:(UISwitch *)sender {
    NSString *key = nil;
    if (sender.tag >= 0 && sender.tag < (NSInteger)_switchKeys.count) {
        key = [_switchKeys objectAtIndex:(NSUInteger)sender.tag];
    }
    if (key.length > 0) AWPrefSetBool(key, sender.isOn);
    AWLog(@"settings toggle %@ = %d", key, sender.isOn);
    if ([self.delegate respondsToSelector:@selector(settingsSheetDidChange)]) {
        [self.delegate settingsSheetDidChange];
    }
}

- (void)aw_versionChanged:(UISegmentedControl *)sender {
    NSArray *versions = @[ @"16.7", @"17.5", @"18.0" ];
    NSInteger idx = sender.selectedSegmentIndex;
    if (idx < 0 || idx >= (NSInteger)versions.count) return;
    AWPrefSetString(@"StoreSpoofVersion", [versions objectAtIndex:(NSUInteger)idx]);
    if ([self.delegate respondsToSelector:@selector(settingsSheetDidChange)]) {
        [self.delegate settingsSheetDidChange];
    }
}

- (void)aw_repairTapped {
    if ([self.delegate respondsToSelector:@selector(settingsSheetDidTapRepairStore)]) {
        [self.delegate settingsSheetDidTapRepairStore];
    }
}

- (void)aw_loginFixTapped {
    if ([self.delegate respondsToSelector:@selector(settingsSheetDidTapLoginFix)]) {
        [self.delegate settingsSheetDidTapLoginFix];
    }
}

- (void)aw_restartPrefsTapped {
    AWKillProcess("Preferences");
}

- (void)aw_clearSafeBootTapped {
    AWClearSafeBoot();
    AWKillProcess("SpringBoard");
}

- (void)aw_respringTapped {
    if ([self.delegate respondsToSelector:@selector(settingsSheetDidTapRespring)]) {
        [self.delegate settingsSheetDidTapRespring];
    }
}

- (void)aw_doneTapped {
    if ([self.delegate respondsToSelector:@selector(settingsSheetDidTapDone)]) {
        [self.delegate settingsSheetDidTapDone];
    }
}

@end
