#import "AWWallpaperStore.h"
#import "AWPrefs.h"
#import "AWImageUtil.h"

static const CGFloat kAWFullW = 750.0;
static const CGFloat kAWFullH = 1334.0;
static const CGFloat kAWThumbW = 360.0;
static const CGFloat kAWThumbH = 640.0;

@implementation AWWallpaperStore {
    NSMutableArray *_themes;
    NSInteger _currentIndex;
    NSInteger _revision;
    BOOL _loaded;
    BOOL _dirty;
    dispatch_queue_t _workQueue;
}

+ (NSString *)wallsDirectory {
    return AWEnsureDirectory([AWAppSupportDir() stringByAppendingPathComponent:@"walls"]);
}

+ (NSString *)pathForFile:(NSString *)file {
    if (file.length == 0) return nil;
    return [[self wallsDirectory] stringByAppendingPathComponent:file];
}

+ (instancetype)sharedStore {
    static AWWallpaperStore *store = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ store = [[self alloc] init]; });
    return store;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _themes = [NSMutableArray array];
        _workQueue = dispatch_queue_create("com.qwenwork.aodwake.store", DISPATCH_QUEUE_SERIAL);
        _revision = 1;
    }
    return self;
}

- (NSString *)plistPath {
    return [AWAppSupportDir() stringByAppendingPathComponent:@"wallpapers.plist"];
}

#pragma mark - 访问

- (void)ensureLoaded {
    if (_loaded) return;
    _loaded = YES;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *root = [NSDictionary dictionaryWithContentsOfFile:[self plistPath]];
    if ([root isKindOfClass:[NSDictionary class]]) {
        id items = [root objectForKey:@"items"];
        if ([items isKindOfClass:[NSArray class]]) {
            for (id obj in (NSArray *)items) {
                if (![obj isKindOfClass:[NSDictionary class]]) continue;
                AWTheme *t = [AWTheme themeWithDictionary:obj];
                if (t.file.length == 0) continue;
                if (![fm fileExistsAtPath:[AWWallpaperStore pathForFile:t.file]]) continue;
                [_themes addObject:t];
            }
        }
        _currentIndex = (NSInteger)[[root objectForKey:@"current"] integerValue];
    }
    if (_themes.count == 0) {
        [self migrateLegacyWallX];
    }
    [self clampCurrent];
    AWLog(@"store loaded: %ld wallpaper(s), current=%ld", (long)_themes.count, (long)_currentIndex);
}

- (void)clampCurrent {
    if (_themes.count == 0) {
        _currentIndex = 0;
        return;
    }
    if (_currentIndex < 0) _currentIndex = 0;
    if (_currentIndex >= (NSInteger)_themes.count) _currentIndex = (NSInteger)_themes.count - 1;
}

- (NSInteger)count {
    [self ensureLoaded];
    return (NSInteger)_themes.count;
}

- (NSInteger)currentIndex {
    [self ensureLoaded];
    [self clampCurrent];
    return _currentIndex;
}

- (NSArray *)themes {
    [self ensureLoaded];
    return [_themes copy];
}

- (AWTheme *)themeAtIndex:(NSInteger)index {
    [self ensureLoaded];
    if (index < 0 || index >= (NSInteger)_themes.count) return nil;
    return [_themes objectAtIndex:(NSUInteger)index];
}

- (AWTheme *)currentTheme {
    [self ensureLoaded];
    [self clampCurrent];
    if (_themes.count == 0) return nil;
    return [_themes objectAtIndex:(NSUInteger)_currentIndex];
}

- (NSInteger)revision {
    [self ensureLoaded];
    return _revision;
}

- (AWTheme *)ensureStyleTheme {
    [self ensureLoaded];
    if (_themes.count == 0) {
        AWTheme *t = [AWTheme themeWithDefaults];
        t.identifier = @"__style__";
        t.file = @"";
        t.depth = NO;
        t.depthAvailable = NO;
        [_themes addObject:t];
        _currentIndex = 0;
        _revision++;
        [self saveNow];
        AWLog(@"style-only theme created (no wallpaper)");
    }
    [self clampCurrent];
    return [_themes objectAtIndex:(NSUInteger)_currentIndex];
}

#pragma mark - 修改

- (void)selectIndex:(NSInteger)index {
    [self ensureLoaded];
    [self clampCurrent];
    if (_themes.count == 0) return;
    if (index < 0) index = 0;
    if (index >= (NSInteger)_themes.count) index = (NSInteger)_themes.count - 1;
    if (index == _currentIndex) return;
    _currentIndex = index;
    _revision++;
    [self saveNow];
    AWLog(@"current wallpaper -> %ld", (long)_currentIndex);
}

- (void)noteThemeEdited {
    [self ensureLoaded];
    _revision++;
    _dirty = YES;
}

- (void)saveNow {
    if (!_loaded) return;
    NSMutableArray *items = [NSMutableArray arrayWithCapacity:_themes.count];
    for (AWTheme *t in _themes) {
        [items addObject:[t dictionaryRepresentation]];
    }
    NSDictionary *root = @{
        @"version": @1,
        @"current": [NSNumber numberWithInteger:_currentIndex],
        @"items": items,
    };
    NSString *path = [self plistPath];
    AWEnsureDirectory(AWAppSupportDir());
    BOOL ok = [root writeToFile:path atomically:YES];
    if (ok) _dirty = NO;
    AWLog(@"store saved: %d (%ld items, current=%ld)", ok, (long)_themes.count, (long)_currentIndex);
}

#pragma mark - 图片处理（在后台队列调用）

- (void)writeData:(NSData *)data toFile:(NSString *)name {
    if (!data || name.length == 0) return;
    NSString *p = [AWWallpaperStore pathForFile:name];
    if (p) [data writeToFile:p atomically:YES];
}

/// 把用户图片裁切为壁纸并生成缩略图、景深前景层。返回新主题（不含存储动作）。
- (AWTheme *)processImage:(UIImage *)image inheritFrom:(AWTheme *)base identifier:(NSString *)ident {
    if (!image) return nil;
    CGSize fullSize = CGSizeMake(kAWFullW, kAWFullH);
    UIImage *full = AWCroppedWallpaper(image, fullSize);
    if (!full) return nil;

    NSString *file = [ident stringByAppendingString:@".jpg"];
    NSData *fullData = AWJPEGData(full, 0.90);
    if (!fullData) return nil;
    if (![fullData writeToFile:[AWWallpaperStore pathForFile:file] atomically:YES]) return nil;

    UIImage *thumb = AWScaleImageToSize(full, CGSizeMake(kAWThumbW, kAWThumbH), YES);
    [self writeData:AWJPEGData(thumb, 0.82) toFile:[ident stringByAppendingString:@"_thumb.jpg"]];

    BOOL depthAvailable = NO;
    NSArray *faces = AWDetectFacesInImage(full);
    if (faces.count > 0) {
        CGRect face = [[faces objectAtIndex:0] CGRectValue];
        // 估算时钟可能出现的区域（上方 4% ~ 34% 高度），主体椭圆必须与之相交，景深才有意义
        CGRect clockZone = CGRectMake(fullSize.width * 0.06, fullSize.height * 0.04,
                                      fullSize.width * 0.88, fullSize.height * 0.30);
        CGFloat cx = CGRectGetMidX(face);
        CGFloat cy = CGRectGetMidY(face) + face.size.height * 0.42;
        CGFloat rx = face.size.width * 1.50;
        CGFloat ry = face.size.height * 1.85;
        CGRect subject = CGRectMake(cx - rx, cy - ry, rx * 2.0, ry * 2.0);
        if (CGRectIntersectsRect(subject, clockZone)) {
            UIImage *fg = AWCreateDepthForeground(full, face);
            NSData *fgData = fg ? UIImagePNGRepresentation(fg) : nil;
            if (fgData && [fgData writeToFile:[AWWallpaperStore pathForFile:[ident stringByAppendingString:@"_fg.png"]] atomically:YES]) {
                UIImage *fgThumb = AWScaleImageToSize(fg, CGSizeMake(kAWThumbW, kAWThumbH), YES);
                NSData *fgThumbData = fgThumb ? UIImagePNGRepresentation(fgThumb) : nil;
                [self writeData:fgThumbData toFile:[ident stringByAppendingString:@"_fg_thumb.png"]];
                depthAvailable = YES;
            }
        }
        AWLog(@"face detected for %@: depthAvailable=%d", ident, depthAvailable);
    }

    AWTheme *t = base ? [base copy] : [AWTheme themeWithDefaults];
    t.identifier = ident;
    t.file = file;
    t.depthAvailable = depthAvailable;
    t.depth = depthAvailable;   // 检测到人像时默认开启景深，可在「自定锁屏」里单独关闭
    t.createdAt = (NSInteger)[[NSDate date] timeIntervalSince1970];
    return t;
}

- (void)addWallpaperWithImage:(UIImage *)image completion:(void (^)(NSInteger newIndex))completion {
    if (!image) {
        if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(-1); });
        return;
    }
    [self ensureLoaded];
    AWTheme *base = [[self currentTheme] copy];
    NSString *ident = [[NSUUID UUID] UUIDString];
    dispatch_async(_workQueue, ^{
        @autoreleasepool {
            AWTheme *t = [self processImage:image inheritFrom:base identifier:ident];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!t) {
                    if (completion) completion(-1);
                    return;
                }
                [self->_themes addObject:t];
                self->_currentIndex = (NSInteger)self->_themes.count - 1;
                self->_revision++;
                [self saveNow];
                AWLog(@"wallpaper added: total=%ld depth=%d", (long)self->_themes.count, t.depthAvailable);
                if (completion) completion(self->_currentIndex);
            });
        }
    });
}

- (BOOL)removeIndex:(NSInteger)index {
    [self ensureLoaded];
    if (index < 0 || index >= (NSInteger)_themes.count) return NO;
    AWTheme *t = [_themes objectAtIndex:(NSUInteger)index];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray *files = [NSMutableArray array];
    if (t.file.length > 0) [files addObject:t.file];
    if (t.identifier.length > 0) {
        [files addObject:[t.identifier stringByAppendingString:@"_thumb.jpg"]];
        [files addObject:[t.identifier stringByAppendingString:@"_fg.png"]];
        [files addObject:[t.identifier stringByAppendingString:@"_fg_thumb.png"]];
    }
    for (NSString *f in files) {
        NSString *p = [AWWallpaperStore pathForFile:f];
        if (p && [fm fileExistsAtPath:p]) [fm removeItemAtPath:p error:NULL];
    }
    [_themes removeObjectAtIndex:(NSUInteger)index];
    if (_themes.count == 0) {
        _currentIndex = 0;
    } else if (index < _currentIndex) {
        _currentIndex--;
    } else if (index == _currentIndex && _currentIndex >= (NSInteger)_themes.count) {
        _currentIndex = (NSInteger)_themes.count - 1;
    }
    _revision++;
    [self saveNow];
    AWLog(@"wallpaper removed at %ld: total=%ld current=%ld", (long)index, (long)_themes.count, (long)_currentIndex);
    return YES;
}

#pragma mark - 旧 WallX 迁移

- (void)migrateLegacyWallX {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *legacyPath = @"/var/mobile/Library/Application Support/WallX/lock.jpg";
    if (![fm fileExistsAtPath:legacyPath]) return;
    UIImage *legacy = AWDecodeImageAtPath(legacyPath, 2400);
    if (!legacy) return;

    // 旧偏好：字体 / 颜色 / 大小 / 位置 / 日期 / 压暗
    AWTheme *base = [AWTheme themeWithDefaults];
    id v = nil;
    v = AWLegacyWallXPref(@"clockFont");
    if ([v isKindOfClass:[NSString class]] && [v length] > 0) base.fontName = v;
    NSString *hex = nil;
    v = AWLegacyWallXPref(@"clockColorCustom");
    if ([v isKindOfClass:[NSString class]] && [v length] > 0) {
        CGFloat rr, gg, bb;
        if (AWParseHex(v, &rr, &gg, &bb)) hex = v;
    }
    if (!hex) {
        v = AWLegacyWallXPref(@"clockColor");
        if ([v isKindOfClass:[NSString class]] && [v length] > 0) hex = v;
    }
    if (hex) base.colorHex = hex;
    v = AWLegacyWallXPref(@"clockSize");
    if (v) {
        CGFloat sz = (CGFloat)[v doubleValue];
        CGFloat sc = sz / 92.0;
        if (sc < 0.70) sc = 0.70;
        if (sc > 1.35) sc = 1.35;
        base.scale = sc;
    }
    v = AWLegacyWallXPref(@"clockOffsetY");
    if (v) {
        CGFloat oy = (CGFloat)[v doubleValue];
        if (oy < -90.0) oy = -90.0;
        if (oy > 90.0) oy = 90.0;
        base.offsetY = oy;
    }
    v = AWLegacyWallXPref(@"wallpaperDim");
    if (v) {
        CGFloat dm = (CGFloat)[v doubleValue];
        if (dm < 0.0) dm = 0.0;
        if (dm > 0.7) dm = 0.7;
        base.dim = dm;
    }
    v = AWLegacyWallXPref(@"dateMode");
    if (v) {
        NSInteger dm = [v integerValue];
        // 旧: 0 跟随系统日期, 1 自定义格式, 2 隐藏
        if (dm == 2) base.dateStyle = 2;
        else if (dm == 1) base.dateStyle = 0;
        else base.dateStyle = 1;
    }

    NSString *ident = @"legacy";
    AWTheme *t = [self processImage:legacy inheritFrom:base identifier:ident];
    if (!t) return;
    t.createdAt = (NSInteger)[[NSDate date] timeIntervalSince1970];
    [_themes addObject:t];
    _currentIndex = 0;
    _dirty = YES;
    [self saveNow];
    AWLog(@"migrated legacy WallX wallpaper -> AODWake store");
}

#pragma mark - 图片访问

- (NSString *)thumbFileForTheme:(AWTheme *)theme {
    if (theme.identifier.length > 0) return [theme.identifier stringByAppendingString:@"_thumb.jpg"];
    return theme.file;
}

- (NSString *)depthFileForTheme:(AWTheme *)theme thumb:(BOOL)thumb {
    if (theme.identifier.length == 0) return nil;
    return [theme.identifier stringByAppendingString:(thumb ? @"_fg_thumb.png" : @"_fg.png")];
}

- (UIImage *)fullImageForTheme:(AWTheme *)theme {
    if (!theme || theme.file.length == 0) return nil;
    NSString *p = [AWWallpaperStore pathForFile:theme.file];
    if (!p) return nil;
    return AWDecodeImageAtPath(p, 1400.0);
}

- (UIImage *)thumbImageForTheme:(AWTheme *)theme {
    if (!theme) return nil;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *p = [AWWallpaperStore pathForFile:[self thumbFileForTheme:theme]];
    if (!p || ![fm fileExistsAtPath:p]) p = [AWWallpaperStore pathForFile:theme.file];
    if (!p) return nil;
    return AWDecodeImageAtPath(p, 520.0);
}

- (UIImage *)depthImageForTheme:(AWTheme *)theme {
    if (!theme || !theme.depthAvailable) return nil;
    NSString *p = [AWWallpaperStore pathForFile:[self depthFileForTheme:theme thumb:NO]];
    if (!p || ![[NSFileManager defaultManager] fileExistsAtPath:p]) return nil;
    return AWDecodeImageAtPath(p, 1400.0);
}

- (UIImage *)depthThumbForTheme:(AWTheme *)theme {
    if (!theme || !theme.depthAvailable) return nil;
    NSString *p = [AWWallpaperStore pathForFile:[self depthFileForTheme:theme thumb:YES]];
    if (!p || ![[NSFileManager defaultManager] fileExistsAtPath:p]) return nil;
    return AWDecodeImageAtPath(p, 520.0);
}

@end
