#import "AWWeather.h"
#import "AWPrefs.h"

NSString *const AWWeatherDidUpdateNotification = @"AWWeatherDidUpdateNotification";

static NSString *AWWeatherGlyph(NSInteger code) {
    if (code == 0) return @"☀";
    if (code == 1 || code == 2) return @"☀";
    if (code == 3) return @"☁";
    if (code == 45 || code == 48) return @"≡";
    if (code >= 51 && code <= 67) return @"☂";
    if (code >= 71 && code <= 77) return @"❄";
    if (code >= 80 && code <= 82) return @"☂";
    if (code >= 85 && code <= 86) return @"❄";
    if (code >= 95) return @"⚡";
    return @"☁";
}

@implementation AWWeather {
    NSInteger _tempC;          // -999 表示未知
    NSInteger _code;
    NSString *_city;
    NSTimeInterval _ts;        // 上次成功时间
    NSTimeInterval _lastAttempt;
    BOOL _fetching;
}

+ (instancetype)sharedWeather {
    static AWWeather *w = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ w = [[self alloc] init]; });
    return w;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _tempC = -999;
        _code = -1;
        _ts = 0;
        _lastAttempt = 0;
        [self loadCache];
    }
    return self;
}

- (NSString *)cachePath {
    return [AWAppSupportDir() stringByAppendingPathComponent:@"weather.plist"];
}

- (void)loadCache {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[self cachePath]];
    if (![d isKindOfClass:[NSDictionary class]]) return;
    id v = [d objectForKey:@"temp"];
    if (v) _tempC = [v integerValue];
    v = [d objectForKey:@"code"];
    if (v) _code = [v integerValue];
    v = [d objectForKey:@"city"];
    if ([v isKindOfClass:[NSString class]]) _city = v;
    v = [d objectForKey:@"ts"];
    if (v) _ts = [v doubleValue];
}

- (void)saveCache {
    NSDictionary *d = @{
        @"temp": [NSNumber numberWithInteger:_tempC],
        @"code": [NSNumber numberWithInteger:_code],
        @"city": _city ?: @"",
        @"ts": [NSNumber numberWithDouble:_ts],
    };
    [[NSFileManager defaultManager] createDirectoryAtPath:AWAppSupportDir() withIntermediateDirectories:YES attributes:nil error:NULL];
    [d writeToFile:[self cachePath] atomically:YES];
}

- (NSString *)widgetText {
    if (_tempC == -999) return nil;
    return [NSString stringWithFormat:@"%@ %ld°", AWWeatherGlyph(_code), (long)_tempC];
}

- (void)refreshIfNeeded {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self refreshIfNeeded]; });
        return;
    }
    if (_fetching) return;
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    NSTimeInterval interval = AWPrefBool(@"SmoothMode", NO) ? 7200.0 : 1800.0;
    if (_ts > 0 && now - _ts < interval) return;
    if (_lastAttempt > 0 && now - _lastAttempt < 120.0) return;
    _lastAttempt = now;
    _fetching = YES;
    [self fetchGeo];
}

- (NSURLRequest *)requestWithURL:(NSURL *)url {
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setHTTPMethod:@"GET"];
    [req setTimeoutInterval:12.0];
    [req setValue:@"AODWake/2.0" forHTTPHeaderField:@"User-Agent"];
    return req;
}

- (void)fail {
    dispatch_async(dispatch_get_main_queue(), ^{
        self->_fetching = NO;
        AWLog(@"weather refresh failed");
    });
}

- (void)fetchGeo {
    NSURL *url = [NSURL URLWithString:@"https://ipwho.is/"];
    if (!url) { [self fail]; return; }
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:[self requestWithURL:url]
                                                                  completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
        if (error || !data || data.length == 0) { [self fail]; return; }
        id obj = nil;
        @try {
            obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
        } @catch (NSException *e) {
            obj = nil;
        }
        if (![obj isKindOfClass:[NSDictionary class]]) { [self fail]; return; }
        NSDictionary *d = (NSDictionary *)obj;
        id success = [d objectForKey:@"success"];
        if (success && ![success boolValue]) { [self fail]; return; }
        id lat = [d objectForKey:@"latitude"];
        id lon = [d objectForKey:@"longitude"];
        if (![lat isKindOfClass:[NSNumber class]] || ![lon isKindOfClass:[NSNumber class]]) { [self fail]; return; }
        id city = [d objectForKey:@"city"];
        NSString *cityName = [city isKindOfClass:[NSString class]] ? city : nil;
        [self fetchWeatherWithLat:[lat doubleValue] lon:[lon doubleValue] city:cityName];
    }];
    [task resume];
}

- (void)fetchWeatherWithLat:(double)lat lon:(double)lon city:(NSString *)city {
    NSString *urlStr = [NSString stringWithFormat:@"https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f&current=temperature_2m,weather_code", lat, lon];
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) { [self fail]; return; }
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:[self requestWithURL:url]
                                                                  completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
        if (error || !data || data.length == 0) { [self fail]; return; }
        id obj = nil;
        @try {
            obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
        } @catch (NSException *e) {
            obj = nil;
        }
        if (![obj isKindOfClass:[NSDictionary class]]) { [self fail]; return; }
        id cur = [(NSDictionary *)obj objectForKey:@"current"];
        if (![cur isKindOfClass:[NSDictionary class]]) { [self fail]; return; }
        id temp = [(NSDictionary *)cur objectForKey:@"temperature_2m"];
        id code = [(NSDictionary *)cur objectForKey:@"weather_code"];
        if (![temp isKindOfClass:[NSNumber class]] || ![code isKindOfClass:[NSNumber class]]) { [self fail]; return; }
        NSInteger tempVal = (NSInteger)lround([temp doubleValue]);
        NSInteger codeVal = [code integerValue];
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_tempC = tempVal;
            self->_code = codeVal;
            self->_city = city;
            self->_ts = [[NSDate date] timeIntervalSince1970];
            self->_fetching = NO;
            [self saveCache];
            AWLog(@"weather updated: %ldC code=%ld city=%@", (long)tempVal, (long)codeVal, city ?: @"?");
            [[NSNotificationCenter defaultCenter] postNotificationName:AWWeatherDidUpdateNotification object:nil];
        });
    }];
    [task resume];
}

@end
