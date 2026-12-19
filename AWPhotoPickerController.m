#import "AWPhotoPickerController.h"
#import "AWImageUtil.h"
#import "AWPrefs.h"

@interface AWPhotoCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *thumbView;
@property (nonatomic, copy) NSString *representedPath;
@end

@implementation AWPhotoCell
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor colorWithWhite:0.12 alpha:1.0];
        _thumbView = [[UIImageView alloc] initWithFrame:self.contentView.bounds];
        _thumbView.contentMode = UIViewContentModeScaleAspectFill;
        _thumbView.clipsToBounds = YES;
        _thumbView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _thumbView.backgroundColor = [UIColor colorWithWhite:0.12 alpha:1.0];
        [self.contentView addSubview:_thumbView];
    }
    return self;
}
- (void)prepareForReuse {
    [super prepareForReuse];
    self.representedPath = nil;
    self.thumbView.image = nil;
}
@end

@implementation AWPhotoPickerController {
    UILabel *_titleLabel;
    UIButton *_cancelButton;
    UICollectionView *_cv;
    UILabel *_emptyLabel;
    NSArray *_paths;
    NSCache *_thumbs;
    NSMutableSet *_loading;
    BOOL _busy;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.04 green:0.04 blue:0.06 alpha:1.0];
    _thumbs = [[NSCache alloc] init];
    _thumbs.countLimit = 90;
    _loading = [NSMutableSet set];

    CGRect sb = [[UIScreen mainScreen] bounds];
    UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, sb.size.width, 64.0)];
    bar.backgroundColor = [UIColor clearColor];
    bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:bar];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 30.0, sb.size.width, 22.0)];
    _titleLabel.text = @"选择照片";
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    _titleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [bar addSubview:_titleLabel];

    _cancelButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _cancelButton.frame = CGRectMake(12.0, 24.0, 64.0, 34.0);
    [_cancelButton setTitle:@"取消" forState:UIControlStateNormal];
    [_cancelButton setTitleColor:[UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1.0] forState:UIControlStateNormal];
    _cancelButton.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightMedium];
    [_cancelButton addTarget:self action:@selector(aw_cancelTapped) forControlEvents:UIControlEventTouchUpInside];
    [bar addSubview:_cancelButton];

    UICollectionViewFlowLayout *flow = [[UICollectionViewFlowLayout alloc] init];
    CGFloat spacing = 3.0;
    CGFloat side = floor((sb.size.width - spacing * 4.0) / 3.0);
    flow.itemSize = CGSizeMake(side, side);
    flow.minimumInteritemSpacing = spacing;
    flow.minimumLineSpacing = spacing;
    flow.sectionInset = UIEdgeInsetsMake(spacing, spacing, spacing, spacing);

    _cv = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 64.0, sb.size.width, sb.size.height - 64.0) collectionViewLayout:flow];
    _cv.backgroundColor = [UIColor clearColor];
    _cv.dataSource = self;
    _cv.delegate = self;
    _cv.alwaysBounceVertical = YES;
    _cv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [_cv registerClass:[AWPhotoCell class] forCellWithReuseIdentifier:@"AWPhotoCell"];
    [self.view addSubview:_cv];

    _emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(24.0, sb.size.height * 0.36, sb.size.width - 48.0, 80.0)];
    _emptyLabel.numberOfLines = 0;
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.55];
    _emptyLabel.font = [UIFont systemFontOfSize:15.0];
    _emptyLabel.text = @"正在读取相册…";
    [self.view addSubview:_emptyLabel];

    [self aw_loadPaths];
}

- (void)aw_cancelTapped {
    if ([self.delegate respondsToSelector:@selector(photoPickerDidCancel:)]) {
        [self.delegate photoPickerDidCancel:self];
    }
}

- (void)aw_loadPaths {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        @autoreleasepool {
            NSMutableArray *found = [NSMutableArray array];
            NSArray *exts = @[@"jpg", @"jpeg", @"png", @"heic", @"heif"];
            NSArray *dirs = @[ @"/var/mobile/Media/DCIM", @"/var/mobile/Documents/AODWake" ];
            NSFileManager *fm = [NSFileManager defaultManager];
            for (NSString *dir in dirs) {
                NSDirectoryEnumerator *en = [fm enumeratorAtPath:dir];
                int count = 0;
                for (NSString *rel in en) {
                    NSString *ext = [[rel pathExtension] lowercaseString];
                    if (![exts containsObject:ext]) continue;
                    NSString *name = [rel lastPathComponent];
                    if ([name hasPrefix:@"."]) continue;
                    NSString *full = [dir stringByAppendingPathComponent:rel];
                    NSDictionary *attrs = [fm attributesOfItemAtPath:full error:NULL];
                    NSDate *mdate = attrs ? [attrs objectForKey:NSFileModificationDate] : nil;
                    if (!mdate) mdate = [NSDate distantPast];
                    [found addObject:@{ @"path": full, @"date": mdate }];
                    if (++count > 1500) break;
                }
            }
            [found sortUsingComparator:^NSComparisonResult(id a, id b) {
                NSDate *da = [(NSDictionary *)a objectForKey:@"date"];
                NSDate *db = [(NSDictionary *)b objectForKey:@"date"];
                return [db compare:da];
            }];
            NSMutableArray *paths = [NSMutableArray arrayWithCapacity:found.count];
            for (NSDictionary *d in found) [paths addObject:[d objectForKey:@"path"]];

            dispatch_async(dispatch_get_main_queue(), ^{
                self->_paths = [paths copy];
                [self->_cv reloadData];
                if (self->_paths.count > 0) {
                    self->_emptyLabel.hidden = YES;
                } else {
                    self->_emptyLabel.hidden = NO;
                    self->_emptyLabel.text = @"没有找到照片\n可以把图片放到 /var/mobile/Documents/AODWake/ 后再试";
                }
                AWLog(@"photo picker: %ld photo(s)", (long)self->_paths.count);
            });
        }
    });
}

#pragma mark - UICollectionView

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return (NSInteger)_paths.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    AWPhotoCell *cell = (AWPhotoCell *)[collectionView dequeueReusableCellWithReuseIdentifier:@"AWPhotoCell" forIndexPath:indexPath];
    if (indexPath.item < 0 || indexPath.item >= (NSInteger)_paths.count) return cell;
    NSString *path = [_paths objectAtIndex:(NSUInteger)indexPath.item];
    cell.representedPath = path;
    UIImage *thumb = [_thumbs objectForKey:path];
    if (thumb) {
        cell.thumbView.image = thumb;
        return cell;
    }
    cell.thumbView.image = nil;
    if (![_loading containsObject:path]) {
        [_loading addObject:path];
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *t = AWDecodeImageAtPath(path, 220.0);
            dispatch_async(dispatch_get_main_queue(), ^{
                [self->_loading removeObject:path];
                if (!t) return;
                [self->_thumbs setObject:t forKey:path];
                NSUInteger idx = [self->_paths indexOfObject:path];
                if (idx == NSNotFound) return;
                AWPhotoCell *c = (AWPhotoCell *)[self->_cv cellForItemAtIndexPath:[NSIndexPath indexPathForItem:(NSInteger)idx inSection:0]];
                if (c && [c.representedPath isEqualToString:path]) c.thumbView.image = t;
            });
        });
    }
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    if (_busy) return;
    if (indexPath.item < 0 || indexPath.item >= (NSInteger)_paths.count) return;
    _busy = YES;
    NSString *path = [_paths objectAtIndex:(NSUInteger)indexPath.item];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        @autoreleasepool {
            UIImage *img = AWDecodeImageAtPath(path, 2400.0);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (img && [self.delegate respondsToSelector:@selector(photoPicker:didPickImage:)]) {
                    [self.delegate photoPicker:self didPickImage:img];
                } else {
                    self->_busy = NO;
                }
            });
        }
    });
}

@end
