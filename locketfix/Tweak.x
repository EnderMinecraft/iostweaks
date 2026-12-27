#import <CloudKit/CloudKit.h>

%hook CKContainer

+ (CKContainer *)defaultContainer {
    return nil;
}

+ (CKContainer *)containerWithIdentifier:(NSString *)containerIdentifier {
    return nil;
}

- (void)accountStatusWithCompletionHandler:(void (^)(CKAccountStatus, NSError *))completionHandler {
    if (completionHandler) {
        NSError *err = [NSError errorWithDomain:CKErrorDomain code:CKErrorNotAuthenticated userInfo:nil];
        completionHandler(CKAccountStatusNoAccount, err);
    }
}

%end
