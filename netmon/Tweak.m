##import <Foundation/Foundation.h>
#import <objc/runtime.h>

static void NetLogLine(NSString *line) {
    NSLog(@"[NetLog] %@", line);
    static dispatch_queue_t q;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("netlog.write", DISPATCH_QUEUE_SERIAL); });

    NSString *entry = [NSString stringWithFormat:@"[%@] %@\n", [NSDate date], line];
    dispatch_async(q, ^{
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        NSString *path = [docs stringByAppendingPathComponent:@"netlog.txt"];
        NSData *data = [entry dataUsingEncoding:NSUTF8StringEncoding];
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (fh) {
            [fh seekToEndOfFile];
            [fh writeData:data];
            [fh closeFile];
        } else {
            [data writeToFile:path atomically:YES];
        }
    });
}

static void (^WrapCompletion(NSURLRequest *req, void (^orig)(NSData *, NSURLResponse *, NSError *)))(NSData *, NSURLResponse *, NSError *) {
    NSString *method = req.HTTPMethod ?: @"GET";
    NSString *url = req.URL.absoluteString ?: @"(nil)";
    return ^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (err) {
            NetLogLine([NSString stringWithFormat:@"FAIL %@ %@ -> %@ (%ld): %@",
                        method, url, err.domain, (long)err.code, err.localizedDescription]);
        } else if ([resp isKindOfClass:[NSHTTPURLResponse class]]) {
            NSInteger code = ((NSHTTPURLResponse *)resp).statusCode;
            if (code >= 400 && data.length > 0) {
                NSString *body = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"<binary>";
                if (body.length > 300) body = [body substringToIndex:300];
                NetLogLine([NSString stringWithFormat:@"HTTP %ld %@ %@ | %@", (long)code, method, url, body]);
            } else {
                NetLogLine([NSString stringWithFormat:@"HTTP %ld %@ %@", (long)code, method, url]);
            }
        } else {
            NetLogLine([NSString stringWithFormat:@"DONE %@ %@", method, url]);
        }
        if (orig) orig(data, resp, err);
    };
}

static IMP orig_dataTaskWithReqComp = NULL;
static NSURLSessionDataTask *hook_dataTaskWithReqComp(id self, SEL _cmd, NSURLRequest *req, void (^completion)(NSData *, NSURLResponse *, NSError *)) {
    typedef NSURLSessionDataTask *(*Fn)(id, SEL, NSURLRequest *, void (^)(NSData *, NSURLResponse *, NSError *));
    return ((Fn)orig_dataTaskWithReqComp)(self, _cmd, req, WrapCompletion(req, completion));
}

static IMP orig_dataTaskWithReq = NULL;
static NSURLSessionDataTask *hook_dataTaskWithReq(id self, SEL _cmd, NSURLRequest *req) {
    typedef NSURLSessionDataTask *(*Fn)(id, SEL, NSURLRequest *);
    NetLogLine([NSString stringWithFormat:@"START(delegate) %@ %@", req.HTTPMethod ?: @"GET", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_dataTaskWithReq)(self, _cmd, req);
}

static IMP orig_uploadDataComp = NULL;
static NSURLSessionUploadTask *hook_uploadDataComp(id self, SEL _cmd, NSURLRequest *req, NSData *bodyData, void (^completion)(NSData *, NSURLResponse *, NSError *)) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *, NSData *, void (^)(NSData *, NSURLResponse *, NSError *));
    NetLogLine([NSString stringWithFormat:@"UPLOAD(data,%luB) %@ %@", (unsigned long)bodyData.length, req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadDataComp)(self, _cmd, req, bodyData, WrapCompletion(req, completion));
}

static IMP orig_uploadFileComp = NULL;
static NSURLSessionUploadTask *hook_uploadFileComp(id self, SEL _cmd, NSURLRequest *req, NSURL *fileURL, void (^completion)(NSData *, NSURLResponse *, NSError *)) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *, NSURL *, void (^)(NSData *, NSURLResponse *, NSError *));
    NetLogLine([NSString stringWithFormat:@"UPLOAD(file,%@) %@ %@", fileURL.lastPathComponent, req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadFileComp)(self, _cmd, req, fileURL, WrapCompletion(req, completion));
}

static IMP orig_uploadData = NULL;
static NSURLSessionUploadTask *hook_uploadData(id self, SEL _cmd, NSURLRequest *req, NSData *bodyData) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *, NSData *);
    NetLogLine([NSString stringWithFormat:@"UPLOAD(delegate,data,%luB) %@ %@", (unsigned long)bodyData.length, req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadData)(self, _cmd, req, bodyData);
}

static IMP orig_uploadFile = NULL;
static NSURLSessionUploadTask *hook_uploadFile(id self, SEL _cmd, NSURLRequest *req, NSURL *fileURL) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *, NSURL *);
    NetLogLine([NSString stringWithFormat:@"UPLOAD(delegate,file,%@) %@ %@", fileURL.lastPathComponent, req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadFile)(self, _cmd, req, fileURL);
}

static void Swizzle(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    *origOut = method_setImplementation(m, newImp);
}

__attribute__((constructor))
static void NetLogInit(void) {
    Class cls = objc_getClass("NSURLSession");
    if (!cls) return;
    Swizzle(cls, @selector(dataTaskWithRequest:completionHandler:), (IMP)hook_dataTaskWithReqComp, &orig_dataTaskWithReqComp);
    Swizzle(cls, @selector(dataTaskWithRequest:), (IMP)hook_dataTaskWithReq, &orig_dataTaskWithReq);
    Swizzle(cls, @selector(uploadTaskWithRequest:fromData:completionHandler:), (IMP)hook_uploadDataComp, &orig_uploadDataComp);
    Swizzle(cls, @selector(uploadTaskWithRequest:fromFile:completionHandler:), (IMP)hook_uploadFileComp, &orig_uploadFileComp);
    Swizzle(cls, @selector(uploadTaskWithRequest:fromData:), (IMP)hook_uploadData, &orig_uploadData);
    Swizzle(cls, @selector(uploadTaskWithRequest:fromFile:), (IMP)hook_uploadFile, &orig_uploadFile);
    NetLogLine(@"--- NetLog loaded ---");
}
