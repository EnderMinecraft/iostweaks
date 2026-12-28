#import <Foundation/Foundation.h>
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
        }
        if (orig) orig(data, resp, err);
    };
}

// --- Delegate completion hook (deduped) ---
static NSMutableSet *gHookedClasses = nil;
static NSMutableDictionary *gOrigComplete = nil;

static void hook_didComplete(id self, SEL _cmd, NSURLSession *session, NSURLSessionTask *task, NSError *error) {
    NSString *url = task.originalRequest.URL.absoluteString ?: task.currentRequest.URL.absoluteString ?: @"(nil)";
    NSString *method = task.originalRequest.HTTPMethod ?: @"?";
    NSInteger code = 0;
    if ([task.response isKindOfClass:[NSHTTPURLResponse class]]) {
        code = ((NSHTTPURLResponse *)task.response).statusCode;
    }
    if (error) {
        NetLogLine([NSString stringWithFormat:@"DELEGATE FAIL HTTP %ld %@ %@ -> %@ (%ld): %@ | userInfo=%@",
                    (long)code, method, url, error.domain, (long)error.code, error.localizedDescription, error.userInfo]);
    } else if (code > 0) {
        NetLogLine([NSString stringWithFormat:@"DELEGATE HTTP %ld %@ %@", (long)code, method, url]);
    }

    Class c = [self class];
    IMP orig = NULL;
    while (c) {
        NSValue *v = gOrigComplete[NSStringFromClass(c)];
        if (v) {
            orig = (IMP)[v pointerValue];
            break;
        }
        c = class_getSuperclass(c);
    }
    if (orig && orig != (IMP)hook_didComplete) {
        typedef void (*Fn)(id, SEL, NSURLSession *, NSURLSessionTask *, NSError *);
        ((Fn)orig)(self, _cmd, session, task, error);
    }
}

static void HookDelegateClass(id delegate) {
    if (!delegate) return;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gHookedClasses = [NSMutableSet new];
        gOrigComplete = [NSMutableDictionary new];
    });
    @synchronized (gHookedClasses) {
        Class cls = [delegate class];
        NSString *name = NSStringFromClass(cls);
        if ([gHookedClasses containsObject:name]) return;
        [gHookedClasses addObject:name];

        SEL sel = @selector(URLSession:task:didCompleteWithError:);
        Method m = class_getInstanceMethod(cls, sel);
        if (m) {
            IMP current = method_getImplementation(m);
            if (current != (IMP)hook_didComplete) {
                IMP orig = method_setImplementation(m, (IMP)hook_didComplete);
                gOrigComplete[name] = [NSValue valueWithPointer:orig];
            }
        }
    }
}

// --- NSURLSessionConfiguration logging ---
static IMP orig_bgConfig = NULL;
static NSURLSessionConfiguration *hook_bgConfigLog(id self, SEL _cmd, NSString *identifier) {
    NetLogLine([NSString stringWithFormat:@"BGCONFIG id=%@", identifier ?: @"(nil)"]);
    typedef NSURLSessionConfiguration *(*Fn)(id, SEL, NSString *);
    NSURLSessionConfiguration *cfg = ((Fn)orig_bgConfig)(self, _cmd, identifier);
    NetLogLine([NSString stringWithFormat:@"BGCONFIG returned id=%@", cfg.identifier ?: @"(nil)"]);
    return cfg;
}

// --- NSURLSession hooks ---
static IMP orig_sessionWithConfigDel = NULL;
static NSURLSession *hook_sessionWithConfigDel(id self, SEL _cmd, NSURLSessionConfiguration *cfg, id delegate, NSOperationQueue *queue) {
    HookDelegateClass(delegate);
    NetLogLine([NSString stringWithFormat:@"SESSION cfgId=%@ delegate=%@", cfg.identifier ?: @"(nil)", delegate ? NSStringFromClass([delegate class]) : @"(nil)"]);
    typedef NSURLSession *(*Fn)(id, SEL, NSURLSessionConfiguration *, id, NSOperationQueue *);
    return ((Fn)orig_sessionWithConfigDel)(self, _cmd, cfg, delegate, queue);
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

static IMP orig_uploadFile = NULL;
static NSURLSessionUploadTask *hook_uploadFile(id self, SEL _cmd, NSURLRequest *req, NSURL *fileURL) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *, NSURL *);
    BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:fileURL.path];
    unsigned long long size = exists ? [[[NSFileManager defaultManager] attributesOfItemAtPath:fileURL.path error:nil] fileSize] : 0;
    NetLogLine([NSString stringWithFormat:@"UPLOAD(delegate,file,%@,exists=%d,size=%llu) %@ %@",
                fileURL.lastPathComponent, exists, size, req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadFile)(self, _cmd, req, fileURL);
}

static IMP orig_uploadFileComp = NULL;
static NSURLSessionUploadTask *hook_uploadFileComp(id self, SEL _cmd, NSURLRequest *req, NSURL *fileURL, void (^completion)(NSData *, NSURLResponse *, NSError *)) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *, NSURL *, void (^)(NSData *, NSURLResponse *, NSError *));
    BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:fileURL.path];
    unsigned long long size = exists ? [[[NSFileManager defaultManager] attributesOfItemAtPath:fileURL.path error:nil] fileSize] : 0;
    NetLogLine([NSString stringWithFormat:@"UPLOAD(comp,file,%@,exists=%d,size=%llu) %@ %@",
                fileURL.lastPathComponent, exists, size, req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadFileComp)(self, _cmd, req, fileURL, WrapCompletion(req, completion));
}

static IMP orig_uploadData = NULL;
static NSURLSessionUploadTask *hook_uploadData(id self, SEL _cmd, NSURLRequest *req, NSData *bodyData) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *, NSData *);
    NetLogLine([NSString stringWithFormat:@"UPLOAD(delegate,data,%luB) %@ %@",
                (unsigned long)bodyData.length, req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadData)(self, _cmd, req, bodyData);
}

static IMP orig_uploadDataComp = NULL;
static NSURLSessionUploadTask *hook_uploadDataComp(id self, SEL _cmd, NSURLRequest *req, NSData *bodyData, void (^completion)(NSData *, NSURLResponse *, NSError *)) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *, NSData *, void (^)(NSData *, NSURLResponse *, NSError *));
    NetLogLine([NSString stringWithFormat:@"UPLOAD(comp,data,%luB) %@ %@",
                (unsigned long)bodyData.length, req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadDataComp)(self, _cmd, req, bodyData, WrapCompletion(req, completion));
}

static IMP orig_uploadStreamed = NULL;
static NSURLSessionUploadTask *hook_uploadStreamed(id self, SEL _cmd, NSURLRequest *req) {
    typedef NSURLSessionUploadTask *(*Fn)(id, SEL, NSURLRequest *);
    NetLogLine([NSString stringWithFormat:@"UPLOAD(streamed) %@ %@", req.HTTPMethod ?: @"POST", req.URL.absoluteString ?: @"(nil)"]);
    return ((Fn)orig_uploadStreamed)(self, _cmd, req);
}

static void SwizzleInstance(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return;
    *origOut = method_setImplementation(m, newImp);
}

static void SwizzleClass(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    Method m = class_getClassMethod(cls, sel);
    if (!m) return;
    *origOut = method_setImplementation(m, newImp);
}

__attribute__((constructor))
static void NetLogInit(void) {
    Class cfgCls = objc_getClass("NSURLSessionConfiguration");
    if (cfgCls) {
        SwizzleClass(cfgCls, @selector(backgroundSessionConfigurationWithIdentifier:), (IMP)hook_bgConfigLog, &orig_bgConfig);
    }

    Class cls = objc_getClass("NSURLSession");
    if (!cls) return;
    SwizzleClass(cls, @selector(sessionWithConfiguration:delegate:delegateQueue:), (IMP)hook_sessionWithConfigDel, &orig_sessionWithConfigDel);
    SwizzleInstance(cls, @selector(dataTaskWithRequest:completionHandler:), (IMP)hook_dataTaskWithReqComp, &orig_dataTaskWithReqComp);
    SwizzleInstance(cls, @selector(dataTaskWithRequest:), (IMP)hook_dataTaskWithReq, &orig_dataTaskWithReq);
    SwizzleInstance(cls, @selector(uploadTaskWithRequest:fromFile:), (IMP)hook_uploadFile, &orig_uploadFile);
    SwizzleInstance(cls, @selector(uploadTaskWithRequest:fromFile:completionHandler:), (IMP)hook_uploadFileComp, &orig_uploadFileComp);
    SwizzleInstance(cls, @selector(uploadTaskWithRequest:fromData:), (IMP)hook_uploadData, &orig_uploadData);
    SwizzleInstance(cls, @selector(uploadTaskWithRequest:fromData:completionHandler:), (IMP)hook_uploadDataComp, &orig_uploadDataComp);
    SwizzleInstance(cls, @selector(uploadTaskWithStreamedRequest:), (IMP)hook_uploadStreamed, &orig_uploadStreamed);
    NetLogLine(@"--- NetLog v4 loaded ---");
}
