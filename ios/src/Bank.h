#import <Foundation/Foundation.h>

@interface BankItem : NSObject
@property (nonatomic, copy) NSString *q;
@property (nonatomic, copy) NSString *a;
@property (nonatomic, copy) NSString *e;
@property (nonatomic, copy) NSString *sub;
@property (nonatomic, copy) NSString *normQ;
@end

@interface BankHit : NSObject
@property (nonatomic, assign) NSInteger idx;
@property (nonatomic, assign) double score;
@end

@interface Bank : NSObject

@property (nonatomic, strong) NSMutableArray<BankItem *> *items;
@property (nonatomic, strong) NSMutableArray<BankItem *> *imported;
@property (nonatomic, assign, readonly) NSInteger demoCount;

- (void)load;
- (void)saveImported;
- (void)rebuildIndex;
- (NSArray<BankHit *> *)search:(NSString *)query;
- (NSInteger)subjectCount;

+ (NSString *)norm:(NSString *)s;
+ (NSArray<NSString *> *)toks:(NSString *)s;
+ (NSString *)stripDigits:(NSString *)s;
+ (NSString *)digitsOf:(NSString *)s;

@end
