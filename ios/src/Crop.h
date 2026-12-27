#import <UIKit/UIKit.h>

// 拍完/选完图之后的裁剪页：拖四角改大小，拖中间移动，点"全图"恢复
@interface QDCropController : UIViewController

- (instancetype)initWithImage:(UIImage *)image done:(void (^)(UIImage *cropped))done;

@end
