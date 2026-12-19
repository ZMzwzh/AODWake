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
    t.fontName = @"HelveticaNeue-Thin";
    t.colorHex = @"#FFFFFF";
    t.scale = 1.0;
    t.offsetY = 0.0;
    t.dim = 0.12;
    t.dateStyle = 0;
    t.depth = NO;
    t.depthAvailable = NO;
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
    v = [dict objectForKey:@"createdAt"];
    if (v) t.createdAt = [v integerValue];
    if (!t.depthAvailable) t.depth = NO;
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
            @{@"name": @"HelveticaNeue-Thin", @"title": @"细体"},
            @{@"name": @"HelveticaNeue-UltraLight", @"title": @"超细"},
            @{@"name": @"HelveticaNeue-Light", @"title": @"轻盈"},
            @{@"name": @"HelveticaNeue", @"title": @"标准"},
            @{@"name": @"AvenirNext-UltraLight", @"title": @"极细"},
            @{@"name": @"AvenirNext-Regular", @"title": @"现代"},
            @{@"name": @"AvenirNext-DemiBold", @"title": @"粗黑"},
            @{@"name": @"PingFangSC-Ultralight", @"title": @"苹方极细"},
            @{@"name": @"PingFangSC-Thin", @"title": @"苹方细"},
            @{@"name": @"PingFangSC-Light", @"title": @"苹方轻"},
            @{@"name": @"PingFangSC-Regular", @"title": @"苹方"},
            @{@"name": @"Futura-Medium", @"title": @"几何"},
            @{@"name": @"Didot", @"title": @"衬线"},
            @{@"name": @"Baskerville", @"title": @"古典"},
            @{@"name": @"Copperplate", @"title": @"雕刻"},
            @{@"name": @"SnellRoundhand-Bold", @"title": @"手写"},
            @{@"name": @"SavoyeLetPlain", @"title": @"花体"},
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
    return fontName.length > 0 ? fontName : @"细体";
}

- (NSString *)fontTitle {
    return [AWTheme titleForFont:self.fontName];
}

@end
