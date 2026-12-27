#import "SUI.h"

UIColor *SUIColor(unsigned int hex) {
    return [UIColor colorWithRed:((hex >> 16) & 0xFF) / 255.0
                           green:((hex >> 8) & 0xFF) / 255.0
                            blue:(hex & 0xFF) / 255.0
                           alpha:((hex >> 24) & 0xFF) ? ((hex >> 24) & 0xFF) / 255.0 : 1.0];
}

@implementation PaddedLabel

- (void)drawTextInRect:(CGRect)rect {
    [super drawTextInRect:UIEdgeInsetsInsetRect(rect, self.padding)];
}

- (CGSize)intrinsicContentSize {
    CGSize s = [super intrinsicContentSize];
    return CGSizeMake(s.width + self.padding.left + self.padding.right + 4,
                      s.height + self.padding.top + self.padding.bottom);
}

@end

@implementation SUI

+ (UILabel *)label:(NSString *)text size:(CGFloat)size color:(UIColor *)color bold:(BOOL)bold {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size];
    l.textColor = color;
    l.numberOfLines = 0;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

+ (UILabel *)chip:(NSString *)text bg:(UIColor *)bg fg:(UIColor *)fg {
    PaddedLabel *l = [[PaddedLabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
    l.textColor = fg;
    l.backgroundColor = bg;
    l.padding = UIEdgeInsetsMake(3, 9, 3, 9);
    l.layer.cornerRadius = 10;
    l.layer.masksToBounds = YES;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [l setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [l setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    return l;
}

+ (UIButton *)button:(NSString *)title primary:(BOOL)primary target:(id)target action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    b.layer.cornerRadius = 12;
    b.layer.masksToBounds = YES;
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:46].active = YES;
    if (primary) {
        b.backgroundColor = C_BLUE;
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    } else {
        b.backgroundColor = [UIColor whiteColor];
        b.layer.borderWidth = 1;
        b.layer.borderColor = C_LINE.CGColor;
        [b setTitleColor:C_INK2 forState:UIControlStateNormal];
    }
    if (target && action) [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

+ (UIButton *)smallButton:(NSString *)title target:(id)target action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:13.5];
    b.backgroundColor = C_BLUE_SOFT;
    [b setTitleColor:C_BLUE_DARK forState:UIControlStateNormal];
    b.layer.cornerRadius = 10;
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:34].active = YES;
    if (target && action) [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

+ (UIStackView *)vstack:(CGFloat)spacing {
    UIStackView *s = [[UIStackView alloc] init];
    s.axis = UILayoutConstraintAxisVertical;
    s.spacing = spacing;
    s.alignment = UIStackViewAlignmentFill;
    s.translatesAutoresizingMaskIntoConstraints = NO;
    return s;
}

+ (UIStackView *)hstack:(CGFloat)spacing {
    UIStackView *s = [[UIStackView alloc] init];
    s.axis = UILayoutConstraintAxisHorizontal;
    s.spacing = spacing;
    s.alignment = UIStackViewAlignmentFill;
    s.translatesAutoresizingMaskIntoConstraints = NO;
    return s;
}

+ (UIView *)cardFromStack:(UIStackView *)stack {
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 16;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16],
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-16]
    ]];
    return card;
}

+ (UIView *)noteBox:(NSString *)text {
    UIView *box = [[UIView alloc] init];
    box.backgroundColor = SUIColor(0xF9FAFB);
    box.layer.cornerRadius = 10;
    box.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *inner = [self label:text size:12.5 color:C_INK3 bold:NO];
    [box addSubview:inner];
    [NSLayoutConstraint activateConstraints:@[
        [inner.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:12],
        [inner.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-12],
        [inner.topAnchor constraintEqualToAnchor:box.topAnchor constant:10],
        [inner.bottomAnchor constraintEqualToAnchor:box.bottomAnchor constant:-10]
    ]];
    return box;
}

+ (UIView *)spacer:(CGFloat)height {
    UIView *v = [[UIView alloc] init];
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [v.heightAnchor constraintEqualToConstant:height].active = YES;
    return v;
}

@end
