#import "Bank.h"

@implementation BankItem
@end

@implementation BankHit
@end

@implementation Bank {
    NSMutableDictionary<NSString *, NSMutableArray<NSNumber *> *> *_inv;
    NSMutableDictionary<NSString *, NSNumber *> *_idf;
    NSInteger _demoCount;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _items = [NSMutableArray array];
        _imported = [NSMutableArray array];
        _inv = [NSMutableDictionary dictionary];
        _idf = [NSMutableDictionary dictionary];
    }
    return self;
}

- (NSInteger)demoCount { return _demoCount; }

- (NSString *)userBankPath {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    return [docs stringByAppendingPathComponent:@"user_bank.json"];
}

- (void)load {
    [self.items removeAllObjects];
    [self.imported removeAllObjects];
    _demoCount = 0;

    NSString *demoPath = [[NSBundle mainBundle] pathForResource:@"bank" ofType:@"json"];
    NSArray *demo = [self readArrayFromPath:demoPath];
    for (NSDictionary *o in demo) {
        BankItem *it = [self itemFromDict:o];
        if (it) { [self.items addObject:it]; _demoCount++; }
    }

    NSArray *mine = [self readArrayFromPath:[self userBankPath]];
    for (NSDictionary *o in mine) {
        BankItem *it = [self itemFromDict:o];
        if (it) { [self.imported addObject:it]; [self.items addObject:it]; }
    }
    [self rebuildIndex];
}

- (NSArray *)readArrayFromPath:(NSString *)path {
    if (path == nil || ![[NSFileManager defaultManager] fileExistsAtPath:path]) return @[];
    NSData *d = [NSData dataWithContentsOfFile:path];
    if (d == nil) return @[];
    id obj = [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL];
    return [obj isKindOfClass:[NSArray class]] ? obj : @[];
}

- (BankItem *)itemFromDict:(NSDictionary *)o {
    if (![o isKindOfClass:[NSDictionary class]]) return nil;
    NSString *q = o[@"q"];
    if (![q isKindOfClass:[NSString class]] || q.length == 0) return nil;
    BankItem *it = [[BankItem alloc] init];
    it.q = q;
    it.a = [o[@"a"] isKindOfClass:[NSString class]] ? o[@"a"] : @"";
    it.e = [o[@"e"] isKindOfClass:[NSString class]] ? o[@"e"] : @"";
    NSString *sub = [o[@"sub"] isKindOfClass:[NSString class]] ? o[@"sub"] : @"";
    it.sub = sub.length ? sub : @"其他";
    return it;
}

- (void)saveImported {
    NSMutableArray *arr = [NSMutableArray array];
    for (BankItem *it in self.imported) {
        [arr addObject:@{@"q": it.q ?: @"", @"a": it.a ?: @"", @"e": it.e ?: @"", @"sub": it.sub ?: @""}];
    }
    NSData *d = [NSJSONSerialization dataWithJSONObject:arr options:0 error:NULL];
    [d writeToFile:[self userBankPath] atomically:YES];
}

- (void)rebuildIndex {
    [_inv removeAllObjects];
    [_idf removeAllObjects];

    for (NSInteger i = 0; i < (NSInteger)self.items.count; i++) {
        BankItem *it = self.items[i];
        it.normQ = [Bank norm:it.q];
        NSArray *ts = [Bank toks:[NSString stringWithFormat:@"%@ %@", it.q, it.sub]];
        for (NSString *t in ts) {
            NSMutableArray *p = _inv[t];
            if (p == nil) { p = [NSMutableArray array]; _inv[t] = p; }
            [p addObject:@(i)];
        }
    }

    double n = (double)self.items.count;
    for (NSString *t in _inv) {
        double df = (double)_inv[t].count;
        _idf[t] = @(log(1.0 + n / df) + 1.0);
    }
}

- (NSArray<BankHit *> *)search:(NSString *)query {
    if (query.length == 0) return @[];
    NSArray<NSString *> *qt = [Bank toks:query];
    if (qt.count == 0) return @[];
    NSString *qn = [Bank norm:query];
    if (qn.length == 0) return @[];

    NSMutableDictionary<NSNumber *, NSNumber *> *sc = [NSMutableDictionary dictionary];
    double denom = 0;
    for (NSString *t in qt) {
        NSNumber *iv = _idf[t];
        double w = iv ? iv.doubleValue : 0.55;
        denom += w;
        NSArray *p = _inv[t];
        if (p == nil) continue;
        for (NSNumber *idx in p) {
            double cur = sc[idx] ? sc[idx].doubleValue : 0.0;
            sc[idx] = @(cur + w);
        }
    }
    if (denom <= 0) return @[];

    NSMutableArray<BankHit *> *all = [NSMutableArray array];
    for (NSNumber *key in sc) {
        double s = sc[key].doubleValue / denom;
        BankItem *it = self.items[key.integerValue];
        if (it.normQ.length && qn.length) {
            if ([it.normQ containsString:qn] || [qn containsString:it.normQ]) s += 0.3;
        }
        if (s > 1.0) s = 1.0;
        BankHit *h = [[BankHit alloc] init];
        h.idx = key.integerValue;
        h.score = s;
        [all addObject:h];
    }
    [all sortUsingComparator:^NSComparisonResult(BankHit *a, BankHit *b) {
        if (a.score > b.score) return NSOrderedAscending;
        if (a.score < b.score) return NSOrderedDescending;
        return NSOrderedSame;
    }];

    NSMutableArray<BankHit *> *out = [NSMutableArray array];
    double best = all.count ? all.firstObject.score : 0;
    double cutoff = fmax(0.34, best * 0.6);
    for (BankHit *h in all) {
        if (out.count >= 4) break;
        if (h.score >= cutoff) [out addObject:h];
    }
    return out;
}

- (NSInteger)subjectCount {
    NSMutableSet *set = [NSMutableSet set];
    for (BankItem *it in self.items) [set addObject:it.sub ?: @"其他"];
    return (NSInteger)set.count;
}

#pragma mark - 文本处理

+ (NSString *)norm:(NSString *)s {
    if (s == nil) return @"";
    NSString *t = [s lowercaseString];
    NSString *punct = @"，。、；：？！“”‘’（）《》〈〉【】「」…·,;:?!'\"()[]<>";
    NSMutableString *sb = [NSMutableString stringWithCapacity:t.length];
    for (NSUInteger i = 0; i < t.length; i++) {
        unichar c = [t characterAtIndex:i];
        if (c == 0x3000 || [[NSCharacterSet whitespaceAndNewlineCharacterSet] characterIsMember:c]) continue;
        unichar r = c;
        if (c == 0xFF0B) r = '+';
        else if (c == 0xFF0D || c == 0x2014 || c == 0x2013) r = '-';
        else if (c == 0x00D7 || c == 0xFF0A || c == 0x2715) r = '*';
        else if (c == 0x00F7 || c == 0xFF0F) r = '/';
        else if (c == 0xFF1D) r = '=';
        else if (c == 0xFF05) r = '%';
        else if ([punct rangeOfString:[NSString stringWithCharacters:&c length:1]].location != NSNotFound) continue;
        [sb appendFormat:@"%C", r];
    }
    return sb;
}

+ (void)addCjk:(NSMutableArray *)out run:(NSString *)run {
    if (run.length == 1) { [out addObject:run]; return; }
    for (NSUInteger i = 0; i + 1 < run.length; i++) {
        [out addObject:[run substringWithRange:NSMakeRange(i, 2)]];
    }
}

+ (NSArray<NSString *> *)toks:(NSString *)s {
    NSString *n = [Bank norm:s];
    NSMutableArray *out = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    NSMutableString *cjk = [NSMutableString string];
    NSMutableString *asc = [NSMutableString string];

    void (^flushCjk)(void) = ^{
        if (cjk.length) { [Bank addCjk:out run:cjk]; [cjk setString:@""]; }
    };
    void (^flushAsc)(void) = ^{
        if (asc.length) { if (![seen containsObject:asc]) { [seen addObject:[asc copy]]; [out addObject:[asc copy]]; } [asc setString:@""]; }
    };

    for (NSUInteger i = 0; i < n.length; i++) {
        unichar c = [n characterAtIndex:i];
        if (c >= 0x4E00 && c <= 0x9FA5) {
            flushAsc();
            [cjk appendFormat:@"%C", c];
        } else if ((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '.') {
            flushCjk();
            [asc appendFormat:@"%C", c];
        } else {
            flushCjk();
            flushAsc();
        }
    }
    flushCjk();
    flushAsc();

    NSMutableArray *dedup = [NSMutableArray array];
    NSMutableSet *s2 = [NSMutableSet set];
    for (NSString *x in out) {
        if (![s2 containsObject:x]) { [s2 addObject:x]; [dedup addObject:x]; }
    }
    return dedup;
}

+ (NSString *)stripDigits:(NSString *)s {
    NSString *n = [Bank norm:s];
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"\\d+(\\.\\d+)?" options:0 error:NULL];
    return [re stringByReplacingMatchesInString:n options:0 range:NSMakeRange(0, n.length) withTemplate:@"#"];
}

+ (NSString *)digitsOf:(NSString *)s {
    NSString *n = [Bank norm:s];
    NSMutableArray *list = [NSMutableArray array];
    NSMutableString *cur = [NSMutableString string];
    for (NSUInteger i = 0; i < n.length; i++) {
        unichar c = [n characterAtIndex:i];
        if ((c >= '0' && c <= '9') || c == '.') {
            [cur appendFormat:@"%C", c];
        } else if (cur.length) {
            [list addObject:[cur copy]];
            [cur setString:@""];
        }
    }
    if (cur.length) [list addObject:[cur copy]];
    [list sortUsingSelector:@selector(compare:)];
    return [list componentsJoinedByString:@","];
}

@end
