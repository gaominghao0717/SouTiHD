#import "Ai.h"

@implementation Ai

+ (NSString *)endpoint:(NSString *)base {
    if (base == nil) return @"";
    NSString *b = [base stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([b hasSuffix:@"/"]) b = [b substringToIndex:b.length - 1];
    if (b.length == 0) return @"";
    if ([b hasSuffix:@"/chat/completions"]) return b;
    return [b stringByAppendingString:@"/chat/completions"];
}

+ (void)callWithBase:(NSString *)base
                 key:(NSString *)key
               model:(NSString *)model
            messages:(NSArray *)messages
         temperature:(double)temperature
           maxTokens:(NSInteger)maxTokens
          completion:(AiCallback)completion {

    NSString *url = [Ai endpoint:base];
    if (url.length == 0) { completion(nil, @"还没填接口地址，去设置里填"); return; }

    NSDictionary *body = @{
        @"model": model ?: @"",
        @"messages": messages ?: @[],
        @"temperature": @(temperature),
        @"max_tokens": @(maxTokens)
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:body options:0 error:NULL];
    if (data == nil) { completion(nil, @"请求构造失败"); return; }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    req.HTTPMethod = @"POST";
    req.timeoutInterval = 90;
    [req setValue:@"application/json; charset=utf-8" forHTTPHeaderField:@"Content-Type"];
    if (key.length) [req setValue:[@"Bearer " stringByAppendingString:key] forHTTPHeaderField:@"Authorization"];
    [req setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    req.HTTPBody = data;

    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
    cfg.timeoutIntervalForRequest = 90;
    NSURLSession *session = [NSURLSession sessionWithConfiguration:cfg];
    NSURLSessionDataTask *task = [session dataTaskWithRequest:req completionHandler:^(NSData *respData, NSURLResponse *resp, NSError *err) {
        if (err) {
            completion(nil, err.localizedDescription ?: @"网络错误");
            [session finishTasksAndInvalidate];
            return;
        }
        NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
        id obj = respData ? [NSJSONSerialization JSONObjectWithData:respData options:0 error:NULL] : nil;

        if (code < 200 || code >= 300) {
            NSString *msg = @"";
            if ([obj isKindOfClass:[NSDictionary class]]) {
                id e = obj[@"error"];
                if ([e isKindOfClass:[NSDictionary class]] && e[@"message"]) msg = e[@"message"];
                else if ([obj[@"message"] isKindOfClass:[NSString class]]) msg = obj[@"message"];
            }
            if (msg.length == 0) msg = [[NSString alloc] initWithData:respData encoding:NSUTF8StringEncoding] ?: @"";
            if (msg.length > 160) msg = [[msg substringToIndex:160] stringByAppendingString:@"…"];
            completion(nil, [NSString stringWithFormat:@"接口返回 %ld：%@", (long)code, msg]);
            [session finishTasksAndInvalidate];
            return;
        }

        NSString *text = nil;
        if ([obj isKindOfClass:[NSDictionary class]]) {
            NSArray *choices = obj[@"choices"];
            if ([choices isKindOfClass:[NSArray class]] && choices.count) {
                id c0 = choices.firstObject;
                if ([c0 isKindOfClass:[NSDictionary class]]) {
                    id m = c0[@"message"];
                    if ([m isKindOfClass:[NSDictionary class]]) {
                        id content = m[@"content"];
                        if ([content isKindOfClass:[NSString class]]) text = content;
                        else if ([content isKindOfClass:[NSArray class]]) {
                            NSMutableString *acc = [NSMutableString string];
                            for (id part in content) {
                                if ([part isKindOfClass:[NSDictionary class]] && [part[@"text"] isKindOfClass:[NSString class]]) {
                                    [acc appendString:part[@"text"]];
                                }
                            }
                            text = acc;
                        }
                    }
                }
            }
            // 有些模型（如 glm-4.7-flash 思考模式）正文放在 reasoning_content 里
            NSString *rt = nil;
            if ([obj[@"choices"] isKindOfClass:[NSArray class]]) {
                NSArray *cs = obj[@"choices"];
                if (cs.count) {
                    id c0 = cs.firstObject;
                    if ([c0 isKindOfClass:[NSDictionary class]]) {
                        id m = c0[@"message"];
                        if ([m isKindOfClass:[NSDictionary class]] && [m[@"reasoning_content"] isKindOfClass:[NSString class]]) {
                            rt = m[@"reasoning_content"];
                        }
                    }
                }
            }
            if ([text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length == 0 && rt.length) {
                text = rt;
            }
        }
        text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (text.length == 0) {
            NSString *fr = @"";
            if ([obj isKindOfClass:[NSDictionary class]] && [obj[@"choices"] isKindOfClass:[NSArray class]]) {
                NSArray *cs = obj[@"choices"];
                if (cs.count && [cs.firstObject isKindOfClass:[NSDictionary class]]) {
                    id f = cs.firstObject[@"finish_reason"];
                    if ([f isKindOfClass:[NSString class]]) fr = f;
                }
            }
            NSString *msg = fr.length ? [NSString stringWithFormat:@"模型返回空内容（finish_reason=%@）", fr] : @"模型返回了空内容";
            completion(nil, msg);
        } else {
            completion(text, nil);
        }
        [session finishTasksAndInvalidate];
    }];
    [task resume];
}

@end
