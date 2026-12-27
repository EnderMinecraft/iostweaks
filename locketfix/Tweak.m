#import <Foundation/Foundation.h>
#import <CloudKit/CloudKit.h>
#import <objc/runtime.h>

static CKContainer *hook_nilContainer(id self, SEL _cmd) {
    return nil;
}

static CKContainer *hook_nilContainerWithID(id self, SEL _cmd, NSString *identifier) {
    return nil;
}

static void hook_accountStatus(id self, SEL _cmd, void (^completionHandler)(CKAccountStatus, NSError *)) {
    if (completionHandler) {
        NSError *err = [NSError errorWithDomain:CKErrorDomain code:CKErrorNotAuthenticated userInfo:nil];
        completionHandler(CKAccountStatusNoAccount, err);
    }
}

__attribute__((constructor))
static void LocketCKFixInit(void) {
    Class meta = objc_getMetaClass("CKContainer");
    Class cls = objc_getClass("CKContainer");
    if (!cls || !meta) return;

    Method m1 = class_getClassMethod(cls, @selector(defaultContainer));
    if (m1) method_setImplementation(m1, (IMP)hook_nilContainer);

    Method m2 = class_getClassMethod(cls, @selector(containerWithIdentifier:));
    if (m2) method_setImplementation(m2, (IMP)hook_nilContainerWithID);

    Method m3 = class_getInstanceMethod(cls, @selector(accountStatusWithCompletionHandler:));
    if (m3) method_setImplementation(m3, (IMP)hook_accountStatus);
}
