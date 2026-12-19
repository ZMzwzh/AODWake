#import "AWTheme.h"
#import "AWPrefs.h"

static inline CGFloat aw_clamp(CGFloat v, CGFloat lo, CGFloat hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

@implementation AWTheme

+ (instancetype)themeWithDefaults {
    AWTheme *t = [[AWTheme alloc] init];
    t.identifier = [[NSUUID UUID] UUIDString];
    t.file = @"";
    t.fontName = @"system-rounded";
    t.colorHex = @"#FFFFFF";
    t.scale = 1.0;
    t.offsetY = 0.0;
    t.dim = 0.12;
    t.dateStyle = 0;
    t.depth = NO;
    t.depthAvailable = NO;
    t.styleVersion = 3;
    t.createdAt = (NSInteger)[[NSDate date] timeIntervalSince1970];
    return t;
}

+ (instancetype)themeWithDictionary:(NSDictionary *)dict {
    AWTheme *t = [AWTheme themeWithDefaults];
    if (![dict isKindOfClass:[NSDictionary class]]) return t;
    id v = nil;
    v = [dict objectForKey:@"identifier"];
    if ([v isKindOfClass:[NSString class]] && [v length] > 0) t.identifier = v;
    v = [dict objectForKey:@"file"];
    if ([v isKindOfClass:[NSString class]]) t.file = v;
    v = [dict objectForKey:@"font"];
    if ([v isKindOfClass:[NSString class]] && [v length] > 0) t.fontName = v;
    v = [dict objectForKey:@"color"];
    if ([v isKindOfClass:[NSString class]] && [v length] > 0) t.colorHex = v;
    v = [dict objectForKey:@"scale"];
    if (v) t.scale = aw_clamp((CGFloat)[v doubleValue], 0.70, 1.35);
    v = [dict objectForKey:@"offsetY"];
    if (v) t.offsetY = aw_clamp((CGFloat)[v doubleValue], -90.0, 90.0);
    v = [dict objectForKey:@"dim"];
    if (v) t.dim = aw_clamp((CGFloat)[v doubleValue], 0.0, 0.7);
    v = [dict objectForKey:@"dateStyle"];
    if (v) {
        NSInteger ds = [v integerValue];
        if (ds < 0) ds = 0;
        if (ds > 2) ds = 2;
        t.dateStyle = ds;
    }
    v = [dict objectForKey:@"depth"];
    if (v) t.depth = [v boolValue] ? YES : NO;
    v = [dict objectForKey:@"depthAvailable"];
    if (v) t.depthAvailable = [v boolValue] ? YES : NO;
    v = [dict objectForKey:@"styleVersion"];
    t.styleVersion = v ? [v integerValue] : 1;
    v = [dict objectForKey:@"createdAt"];
    if (v) t.createdAt = [v integerValue];
    if (!t.depthAvailable) t.depth = NO;

    // v3：默认字体换成更圆润的 Arial Rounded 粗体（近似 iOS 16/27 圆润大字）；用户自选字体保留
    if (t.styleVersion < 3) {
        NSArray *oldDefaults = @[ @"system-heavy", @"HelveticaNeue-Thin", @"HelveticaNeue-UltraLight",
                                  @"HelveticaNeue-Light", @"HelveticaNeue" ];
        if ([oldDefaults containsObject:t.fontName] || t.fontName.length == 0) {
            t.fontName = @"system-rounded";
        }
        t.styleVersion = 3;
    }
    return t;
}

- (NSDictionary *)dictionaryRepresentation {
    return @{
        @"identifier": self.identifier ?: @"",
        @"file": self.file ?: @"",
        @"font": self.fontName ?: @"HelveticaNeue-Thin",
        @"color": self.colorHex ?: @"#FFFFFF",
        @"scale": [NSNumber numberWithDouble:(double)self.scale],
        @"offsetY": [NSNumber numberWithDouble:(double)self.offsetY],
        @"dim": [NSNumber numberWithDouble:(double)self.dim],
        @"dateStyle": [NSNumber numberWithInteger:self.dateStyle],
        @"depth": [NSNumber numberWithBool:self.depth],
        @"depthAvailable": [NSNumber numberWithBool:self.depthAvailable],
        @"styleVersion": [NSNumber numberWithInteger:self.styleVersion],
        @"createdAt": [NSNumber numberWithInteger:self.createdAt],
    };
}

- (id)copyWithZone:(NSZone *)zone {
    AWTheme *t = [[AWTheme alloc] init];
    t.identifier = self.identifier;
    t.file = self.file;
    t.fontName = self.fontName;
    t.colorHex = self.colorHex;
    t.scale = self.scale;
    t.offsetY = self.offsetY;
    t.dim = self.dim;
    t.dateStyle = self.dateStyle;
    t.depth = self.depth;
    t.depthAvailable = self.depthAvailable;
    t.styleVersion = self.styleVersion;
    t.createdAt = self.createdAt;
    return t;
}

- (UIColor *)color {
    return AWColorFromHex(self.colorHex, 1.0);
}

- (UIFont *)clockFontForScale:(CGFloat)layoutScale {
    CGFloat size = 92.0 * layoutScale * self.scale;
    if (size < 8.0) size = 8.0;
    return AWFontNamed(self.fontName, size);
}

+ (NSArray *)fontChoices {
    static NSArray *choices = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        choices = @[
            @{@"name": @"system-rounded", @"title": @"圆润 · iOS 16"},
            @{@"name": @"system-heavy", @"title": @"粗体 · iOS 16"},
            @{@"name": @"system-black", @"title": @"特粗"},
            @{@"name": @"system-bold", @"title": @"标准粗体"},
            @{@"name": @"AvenirNext-Heavy", @"title": @"现代特粗"},
            @{@"name": @"AvenirNext-Bold", @"title": @"现代粗体"},
            @{@"name": @"AvenirNext-DemiBold", @"title": @"现代半粗"},
            @{@"name": @"Futura-Bold", @"title": @"几何粗体"},
            @{@"name": @"HelveticaNeue-Bold", @"title": @"经典粗体"},
            @{@"name": @"HelveticaNeue-CondensedBlack", @"title": @"窄黑"},
            @{@"name": @"PingFangSC-Semibold", @"title": @"苹方粗"},
            @{@"name": @"PingFangSC-Medium", @"title": @"苹方中"},
            @{@"name": @"Georgia-Bold", @"title": @"衬线粗"},
            @{@"name": @"Didot-Bold", @"title": @"衬线特粗"},
            @{@"name": @"Baskerville-SemiBold", @"title": @"古典半粗"},
            @{@"name": @"Copperplate-Bold", @"title": @"雕刻粗"},
            @{@"name": @"AvenirNext-Regular", @"title": @"现代"},
            @{@"name": @"AvenirNext-UltraLight", @"title": @"极细"},
            @{@"name": @"HelveticaNeue-Thin", @"title": @"细体"},
            @{@"name": @"SnellRoundhand-Bold", @"title": @"手写"},
        ];
    });
    return choices;
}

+ (NSArray *)colorChoices {
    static NSArray *choices = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        choices = @[
            @{@"hex": @"#FFFFFF", @"title": @"白"},
            @{@"hex": @"#E5E5EA", @"title": @"银"},
            @{@"hex": @"#FFF1DC", @"title": @"暖白"},
            @{@"hex": @"#FFD60A", @"title": @"黄"},
            @{@"hex": @"#FF9F0A", @"title": @"橙"},
            @{@"hex": @"#FF6482", @"title": @"粉"},
            @{@"hex": @"#DA8FFF", @"title": @"紫"},
            @{@"hex": @"#64D2FF", @"title": @"天蓝"},
            @{@"hex": @"#0A84FF", @"title": @"蓝"},
            @{@"hex": @"#63E6BE", @"title": @"薄荷"},
            @{@"hex": @"#32D74B", @"title": @"绿"},
            @{@"hex": @"#FF453A", @"title": @"红"},
            @{@"hex": @"#1C1C1E", @"title": @"墨黑"},
        ];
    });
    return choices;
}

+ (NSString *)titleForFont:(NSString *)fontName {
    for (NSDictionary *d in [AWTheme fontChoices]) {
        if ([[d objectForKey:@"name"] isEqualToString:fontName]) return [d objectForKey:@"title"];
    }
    return fontName.length > 0 ? fontName : @"粗体 · iOS 16";
}

- (NSString *)fontTitle {
    return [AWTheme titleForFont:self.fontName];
}

@end
