#import "Crop.h"

@interface QDCropController () <UIGestureRecognizerDelegate>

@property (nonatomic, strong) UIImage *image;
@property (nonatomic, copy) void (^done)(UIImage *);

@property (nonatomic, strong) UIImageView *iv;
@property (nonatomic, strong) UIView *dim;
@property (nonatomic, strong) CAShapeLayer *dimMask;
@property (nonatomic, strong) UIView *box;
@property (nonatomic, strong) NSMutableArray<UIView *> *handles;

@property (nonatomic, assign) CGRect cropRect;
@property (nonatomic, assign) CGRect imgRect;
@property (nonatomic, assign) BOOL laidOnce;
@property (nonatomic, assign) CGRect panStartRect;
@property (nonatomic, assign) NSInteger corner;

@end

@implementation QDCropController

- (instancetype)initWithImage:(UIImage *)image done:(void (^)(UIImage *))done {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _image = image;
        _done = [done copy];
        _handles = [NSMutableArray array];
        _corner = -1;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    self.iv = [[UIImageView alloc] initWithImage:self.image];
    self.iv.contentMode = UIViewContentModeScaleAspectFit;
    self.iv.userInteractionEnabled = NO;
    [self.view addSubview:self.iv];

    self.dim = [[UIView alloc] init];
    self.dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
    self.dim.userInteractionEnabled = NO;
    self.dimMask = [CAShapeLayer layer];
    self.dimMask.fillRule = kCAFillRuleEvenOdd;
    self.dim.layer.mask = self.dimMask;
    [self.view addSubview:self.dim];

    self.box = [[UIView alloc] init];
    self.box.backgroundColor = [UIColor clearColor];
    self.box.layer.borderColor = [UIColor colorWithRed:0.43 green:0.66 blue:1 alpha:1].CGColor;
    self.box.layer.borderWidth = 1.5;
    [self.view addSubview:self.box];

    UIPanGestureRecognizer *move = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleMove:)];
    move.delegate = self;
    [self.box addGestureRecognizer:move];

    for (NSInteger i = 0; i < 4; i++) {
        UIView *h = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 30, 30)];
        h.backgroundColor = [UIColor whiteColor];
        h.layer.cornerRadius = 8;
        h.layer.borderWidth = 1;
        h.layer.borderColor = [UIColor colorWithWhite:0.2 alpha:1].CGColor;
        h.tag = 100 + i;
        UIPanGestureRecognizer *g = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleCorner:)];
        g.delegate = self;
        [h addGestureRecognizer:g];
        [self.handles addObject:h];
        [self.box addSubview:h];
    }

    [self buildBars];
}

- (void)buildBars {
    UIStackView *top = [[UIStackView alloc] init];
    top.axis = UILayoutConstraintAxisHorizontal;
    top.distribution = UIStackViewDistributionEqualSpacing;
    top.alignment = UIStackViewAlignmentCenter;
    top.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:top];

    UIButton *cancel = [UIButton buttonWithType:UIButtonTypeSystem];
    [cancel setTitle:@"取消" forState:UIControlStateNormal];
    [cancel setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    cancel.titleLabel.font = [UIFont systemFontOfSize:17];
    [cancel addTarget:self action:@selector(cancelTapped) forControlEvents:UIControlEventTouchUpInside];
    [cancel.widthAnchor constraintEqualToConstant:80].active = YES;

    UILabel *tip = [[UILabel alloc] init];
    tip.text = @"拖动白点裁掉多余的部分";
    tip.font = [UIFont systemFontOfSize:13];
    tip.textColor = [UIColor colorWithWhite:0.75 alpha:1];
    tip.textAlignment = NSTextAlignmentCenter;

    UIButton *full = [UIButton buttonWithType:UIButtonTypeSystem];
    [full setTitle:@"全图" forState:UIControlStateNormal];
    [full setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    full.titleLabel.font = [UIFont systemFontOfSize:16];
    [full addTarget:self action:@selector(fullTapped) forControlEvents:UIControlEventTouchUpInside];
    [full.widthAnchor constraintEqualToConstant:80].active = YES;

    [top addArrangedSubview:cancel];
    [top addArrangedSubview:tip];
    [top addArrangedSubview:full];

    UIButton *ok = [UIButton buttonWithType:UIButtonTypeSystem];
    ok.backgroundColor = [UIColor colorWithRed:0.18 green:0.44 blue:0.93 alpha:1];
    [ok setTitle:@"完成" forState:UIControlStateNormal];
    [ok setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    ok.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    ok.layer.cornerRadius = 24;
    ok.translatesAutoresizingMaskIntoConstraints = NO;
    [ok addTarget:self action:@selector(doneTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:ok];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [top.topAnchor constraintEqualToAnchor:safe.topAnchor constant:6],
        [top.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:14],
        [top.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-14],
        [top.heightAnchor constraintEqualToConstant:44],

        [ok.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [ok.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-14],
        [ok.widthAnchor constraintEqualToConstant:150],
        [ok.heightAnchor constraintEqualToConstant:48]
    ]];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];

    CGFloat top = self.view.safeAreaInsets.top + 56;
    CGFloat bottom = self.view.bounds.size.height - self.view.safeAreaInsets.bottom - 76;
    CGRect area = CGRectMake(18, top, self.view.bounds.size.width - 36, MAX(120, bottom - top));

    CGSize is = self.image.size;
    if (is.width <= 0 || is.height <= 0) return;
    CGFloat k = MIN(area.size.width / is.width, area.size.height / is.height);
    CGSize fit = CGSizeMake(round(is.width * k), round(is.height * k));
    self.imgRect = CGRectMake(round(area.origin.x + (area.size.width - fit.width) / 2),
                              round(area.origin.y + (area.size.height - fit.height) / 2),
                              fit.width, fit.height);
    self.iv.frame = self.imgRect;

    if (!self.laidOnce) {
        self.laidOnce = YES;
        CGFloat ix = self.imgRect.size.width * 0.06;
        CGFloat iy = self.imgRect.size.height * 0.06;
        self.cropRect = CGRectInset(self.imgRect, ix, iy);
    } else {
        self.cropRect = CGRectIntersection(self.cropRect, self.imgRect);
        if (CGRectIsNull(self.cropRect) || self.cropRect.size.width < 40 || self.cropRect.size.height < 40) {
            self.cropRect = self.imgRect;
        }
    }
    [self refreshVisuals];
}

- (void)refreshVisuals {
    self.box.frame = self.cropRect;

    UIBezierPath *p = [UIBezierPath bezierPathWithRect:self.view.bounds];
    [p appendPath:[UIBezierPath bezierPathWithRect:self.cropRect]];
    self.dimMask.path = p.CGPath;
    self.dim.frame = self.view.bounds;

    NSArray *pts = @[@[@(0), @(0)], @[@(1), @(0)], @[@(0), @(1)], @[@(1), @(1)]];
    CGFloat b = 30.0;
    for (NSInteger i = 0; i < self.handles.count; i++) {
        UIView *h = self.handles[i];
        CGFloat fx = [pts[i][0] doubleValue];
        CGFloat fy = [pts[i][1] doubleValue];
        h.center = CGPointMake(b / 2 + fx * (self.cropRect.size.width - b),
                               b / 2 + fy * (self.cropRect.size.height - b));
    }
}

- (void)handleMove:(UIPanGestureRecognizer *)g {
    CGPoint t = [g translationInView:self.view];
    if (g.state == UIGestureRecognizerStateBegan) {
        self.corner = -1;
        self.panStartRect = self.cropRect;
    }
    CGRect r = self.panStartRect;
    r.origin.x += t.x;
    r.origin.y += t.y;
    r.origin.x = MAX(self.imgRect.origin.x, MIN(CGRectGetMaxX(self.imgRect) - r.size.width, r.origin.x));
    r.origin.y = MAX(self.imgRect.origin.y, MIN(CGRectGetMaxY(self.imgRect) - r.size.height, r.origin.y));
    self.cropRect = r;
    [self refreshVisuals];
}

- (void)handleCorner:(UIPanGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) {
        self.corner = g.view.tag - 100;
        self.panStartRect = self.cropRect;
    }
    CGPoint t = [g translationInView:self.view];
    CGRect r = self.panStartRect;
    CGFloat minX = CGRectGetMinX(r), maxX = CGRectGetMaxX(r);
    CGFloat minY = CGRectGetMinY(r), maxY = CGRectGetMaxY(r);

    if (self.corner == 0) {
        minX = MAX(self.imgRect.origin.x, MIN(maxX - 60, minX + t.x));
        minY = MAX(self.imgRect.origin.y, MIN(maxY - 60, minY + t.y));
    } else if (self.corner == 1) {
        maxX = MIN(CGRectGetMaxX(self.imgRect), MAX(minX + 60, maxX + t.x));
        minY = MAX(self.imgRect.origin.y, MIN(maxY - 60, minY + t.y));
    } else if (self.corner == 2) {
        minX = MAX(self.imgRect.origin.x, MIN(maxX - 60, minX + t.x));
        maxY = MIN(CGRectGetMaxY(self.imgRect), MAX(minY + 60, maxY + t.y));
    } else if (self.corner == 3) {
        maxX = MIN(CGRectGetMaxX(self.imgRect), MAX(minX + 60, maxX + t.x));
        maxY = MIN(CGRectGetMaxY(self.imgRect), MAX(minY + 60, maxY + t.y));
    }
    self.cropRect = CGRectMake(minX, minY, maxX - minX, maxY - minY);
    [self refreshVisuals];
}

- (void)fullTapped {
    self.cropRect = self.imgRect;
    [self refreshVisuals];
}

- (void)cancelTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)doneTapped {
    UIImage *out = [self croppedImage];
    void (^cb)(UIImage *) = self.done;
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) cb(out);
    }];
}

- (UIImage *)croppedImage {
    UIImage *base = self.image;
    if (base == nil) return nil;
    CGRect r = self.cropRect;
    if (r.size.width < 10 || r.size.height < 10) return base;

    CGFloat k = self.imgRect.size.width / base.size.width;
    if (k <= 0) return base;
    CGRect inImage = CGRectMake((r.origin.x - self.imgRect.origin.x) / k,
                                (r.origin.y - self.imgRect.origin.y) / k,
                                r.size.width / k,
                                r.size.height / k);

    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.scale = 1.0;
    UIGraphicsImageRenderer *ren = [[UIGraphicsImageRenderer alloc] initWithSize:base.size format:fmt];
    UIImage *normal = [ren imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [base drawInRect:CGRectMake(0, 0, base.size.width, base.size.height)];
    }];

    CGFloat pxPerPoint = normal.scale > 0 ? normal.scale : 1.0;
    CGRect px = CGRectMake(inImage.origin.x * pxPerPoint, inImage.origin.y * pxPerPoint,
                           inImage.size.width * pxPerPoint, inImage.size.height * pxPerPoint);
    px = CGRectIntegral(px);
    CGImageRef cg = CGImageCreateWithImageInRect(normal.CGImage, px);
    if (cg == NULL) return base;
    UIImage *crop = [UIImage imageWithCGImage:cg scale:pxPerPoint orientation:UIImageOrientationUp];
    CGImageRelease(cg);
    return crop ?: base;
}

@end
