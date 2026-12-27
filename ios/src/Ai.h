#import <Foundation/Foundation.h>

typedef void (^AiCallback)(NSString *text, NSString *error);

@interface Ai : NSObject

+ (NSString *)endpoint:(NSString *)base;

+ (void)callWithBase:(NSString *)base
                 key:(NSString *)key
               model:(NSString *)model
            messages:(NSArray *)messages
         temperature:(double)temperature
           maxTokens:(NSInteger)maxTokens
          completion:(AiCallback)completion;

@end
