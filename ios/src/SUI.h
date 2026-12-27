#import <UIKit/UIKit.h>

// 统一配色，和安卓版保持一致
UIColor *SUIColor(unsigned int hex);
#define C_BLUE      SUIColor(0x2563EB)
#define C_BLUE_DARK SUIColor(0x1E3A8A)
#define C_BLUE_SOFT SUIColor(0xEFF6FF)
#define C_INK       SUIColor(0x111827)
#define C_INK2      SUIColor(0x374151)
#define C_INK3      SUIColor(0x6B7280)
#define C_LINE      SUIColor(0xE5E7EB)
#define C_BG        SUIColor(0xF6F7FB)
#define C_OK        SUIColor(0x059669)
#define C_OK_SOFT   SUIColor(0xF0FDF7)
#define C_WARN      SUIColor(0xB45309)
#define C_WARN_SOFT SUIColor(0xFFFBEB)
#define C_WARN_LINE SUIColor(0xFDE68A)

@interface PaddedLabel : UILabel
@property (nonatomic, assign) UIEdgeInsets padding;
@end

@interface SUI : NSObject

+ (UILabel *)label:(NSString *)text size:(CGFloat)size color:(UIColor *)color bold:(BOOL)bold;
+ (UILabel *)chip:(NSString *)text bg:(UIColor *)bg fg:(UIColor *)fg;
+ (UIButton *)button:(NSString *)title primary:(BOOL)primary target:(id)target action:(SEL)action;
+ (UIButton *)smallButton:(NSString *)title target:(id)target action:(SEL)action;
+ (UIStackView *)vstack:(CGFloat)spacing;
+ (UIStackView *)hstack:(CGFloat)spacing;
+ (UIView *)cardFromStack:(UIStackView *)stack;
+ (UIView *)noteBox:(NSString *)text;
+ (UIView *)spacer:(CGFloat)height;

@end
