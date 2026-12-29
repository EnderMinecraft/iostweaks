#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <Photos/Photos.h>
#import <StoreKit/StoreKit.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreMotion/CoreMotion.h>
#import <LocalAuthentication/LocalAuthentication.h>
#import <UserNotifications/UserNotifications.h>
#import <objc/runtime.h>

#import "LPConfig.h"
#import "LPMediaTools.h"
#import "LPArchive.h"

// ============================================================
// Preferences (LocketTools)
// ============================================================
static NSString *const kPrefBlockAds       = @"LT_BlockAds";
static NSString *const kPrefKeepAwake      = @"LT_KeepAwake";
static NSString *const kPrefHideReview     = @"LT_HideReview";
static NSString *const kPrefCamGrid        = @"LT_CamGrid";
static NSString *const kPrefCamLevel       = @"LT_CamLevel";
static NSString *const kPrefBackCam        = @"LT_BackCam";
static NSString *const kPrefTorchHold      = @"LT_TorchHold";
static NSString *const kPrefFullPhotoFit   = @"LT_FullPhotoFit";
static NSString *const kPrefFullBrightness = @"LT_FullBrightness";
static NSString *const kPrefPocketLock     = @"LT_PocketLock";
static NSString *const kPrefAutoSave       = @"LT_AutoSave";
static NSString *const kPrefJpegQualityPct = @"LT_JpegQualityPct";
static NSString *const kPrefPureBlackOLED  = @"LT_PureBlackOLED";
static NSString *const kPrefAccentIdx      = @"LT_AccentIdx";
static NSString *const kPrefMuteHaptics    = @"LT_MuteHaptics";
static NSString *const kPrefPortraitLock   = @"LT_PortraitLock";
static NSString *const kPrefDebugBanners   = @"LT_DebugBanners";

static BOOL gPrefPureBlackOLED = NO;
static BOOL gPrefAutoSave      = NO;
static BOOL gPrefCamLevel      = NO;
static BOOL gPrefDebugBanners  = NO;
static __weak UIView *sCachedSendControlsView  = nil;
static __weak UIView *sCachedCapturedContainer = nil;
static NSString *const kPrefAppLock        = @"LT_AppLock";
static NSString *const kPrefPrivacyShield  = @"LT_PrivacyShield";
static NSString *const kPrefNotifPrivacy   = @"LT_NotifPrivacy";
static NSString *const kPrefCaptionPhrases = @"LT_CaptionPhrases";
static NSString *const kPrefFriendBooks    = @"LT_FriendNicknames";

static BOOL LTPref(NSString *key, BOOL def) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    return [d objectForKey:key] ? [d boolForKey:key] : def;
}

static void LTSetPref(NSString *key, BOOL val) {
    [[NSUserDefaults standardUserDefaults] setBool:val forKey:key];
}
static void LTSyncCachedPrefs(void) {
    gPrefPureBlackOLED = LTPref(kPrefPureBlackOLED, NO);
    gPrefAutoSave      = LTPref(kPrefAutoSave, NO);
    gPrefCamLevel      = LTPref(kPrefCamLevel, NO);
    gPrefDebugBanners  = LTPref(kPrefDebugBanners, NO);
}

static NSInteger LTIntPref(NSString *key, NSInteger def) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    return [d objectForKey:key] ? [d integerForKey:key] : def;
}

static void LTSetIntPref(NSString *key, NSInteger val) {
    [[NSUserDefaults standardUserDefaults] setInteger:val forKey:key];
}

static NSArray<UIColor *> *LTAccentColors(void) {
    return @[
        [UIColor systemBlueColor],
        [UIColor colorWithRed:1.0 green:0.78 blue:0.18 alpha:1.0], // Gold
        [UIColor colorWithRed:1.0 green:0.42 blue:0.38 alpha:1.0], // Coral
        [UIColor colorWithRed:0.20 green:0.82 blue:0.62 alpha:1.0], // Mint
        [UIColor colorWithRed:0.68 green:0.52 blue:0.98 alpha:1.0], // Lavender
        [UIColor colorWithRed:0.24 green:0.68 blue:1.0 alpha:1.0],  // Sky
    ];
}

static NSArray<NSString *> *LTAccentNames(void) {
    return @[@"Default", @"Gold", @"Coral", @"Mint", @"Lavender", @"Sky"];
}

static NSArray<NSNumber *> *LTJpegQualities(void) {
    return @[@(-1.0), @(1.0), @(0.9), @(0.75), @(0.5)];
}

static NSArray<NSString *> *LTJpegQualityNames(void) {
    return @[@"Default", @"100%", @"90%", @"75%", @"50%"];
}

static NSArray<NSString *> *LTVolumeModeNames(void) {
    return @[@"Off", @"Capture Shutter", @"Zoom In / Out"];
}

static UIWindow *LTActiveWindow(void) {
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if (s.activationState == UISceneActivationStateForegroundActive && [s isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in ((UIWindowScene *)s).windows) {
                if (w.isKeyWindow) return w;
            }
            return ((UIWindowScene *)s).windows.firstObject;
        }
    }
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]]) {
            UIWindow *w = ((UIWindowScene *)s).windows.firstObject;
            if (w) return w;
        }
    }
    return nil;
}

static UIViewController *LTTopVC(UIWindow *w) {
    UIViewController *vc = w.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

static UIViewController *LTOwningVC(UIView *view) {
    UIResponder *r = view;
    while (r) {
        if ([r isKindOfClass:[UIViewController class]]) return (UIViewController *)r;
        r = r.nextResponder;
    }
    return nil;
}

static UIViewController *LTFindCameraVC(UIViewController *root) {
    if (!root) return nil;
    NSString *cls = NSStringFromClass([root class]);
    if ([cls containsString:@"Camera"] && [cls containsString:@"ViewController"]) {
        return root;
    }
    if (root.presentedViewController) {
        UIViewController *found = LTFindCameraVC(root.presentedViewController);
        if (found) return found;
    }
    for (UIViewController *child in root.childViewControllers) {
        UIViewController *found = LTFindCameraVC(child);
        if (found) return found;
    }
    return nil;
}

static id LPIvarObject(id obj, const char *name) {
    if (!obj || !name) return nil;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), name);
    if (!iv) return nil;
    const char *enc = ivar_getTypeEncoding(iv);
    if (enc && enc[0] != 0) {
        if (enc[0] != '@' && enc[0] != '#') return nil;
        return object_getIvar(obj, iv);
    }
    // Swift class ivars emit an empty type encoding (""); skip value-type Swift String ivars
    if (strcmp(name, "emojiContent") == 0 || strcmp(name, "md5") == 0 || strcmp(name, "id") == 0) {
        return nil;
    }
    return object_getIvar(obj, iv);
}

static BOOL LPSwizzleInstance(Class cls, SEL sel, IMP newIMP, IMP *origOut) {
    if (!cls) return NO;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NO;
    const char *types = method_getTypeEncoding(m);
    if (origOut) *origOut = method_getImplementation(m);
    if (!class_addMethod(cls, sel, newIMP, types)) {
        method_setImplementation(m, newIMP);
    }
    return YES;
}

static void SwizzleClass(Class cls, SEL sel, IMP newImp, IMP *origOut) {
    if (!cls) return;
    Method m = class_getClassMethod(cls, sel);
    if (!m) return;
    IMP prev = method_setImplementation(m, newImp);
    if (origOut) *origOut = prev;
}

static const void *kLTOrigBgKey = &kLTOrigBgKey;
static BOOL LTIsDarkOpaqueColor(UIColor *color) {
    if (!color) return NO;
    UIColor *resolved = color;
    if (@available(iOS 13.0, *)) {
        static UITraitCollection *sDarkTraits = nil;
        if (!sDarkTraits) sDarkTraits = [UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleDark];
        resolved = [color resolvedColorWithTraitCollection:sDarkTraits];
    }
    CGFloat w = 0, r = 0, g = 0, b = 0, a = 0;
    if ([resolved getRed:&r green:&g blue:&b alpha:&a]) {
        return a > 0.85 && r < 0.22 && g < 0.22 && b < 0.22;
    }
    if ([resolved getWhite:&w alpha:&a]) {
        return a > 0.85 && w < 0.22;
    }
    return NO;
}
static BOOL LTIsOLEDEligibleView(UIView *v) {
    if (!v) return NO;
    return !([v isKindOfClass:[UIControl class]] ||
             [v isKindOfClass:[UILabel class]] ||
             [v isKindOfClass:[UIImageView class]] ||
             [v isKindOfClass:[UITextView class]] ||
             [v isKindOfClass:[UITextField class]] ||
             [v.layer isKindOfClass:[AVCaptureVideoPreviewLayer class]]);
}
static void (*orig_viewSetBgColor)(id, SEL, UIColor *) = NULL;
static void hook_viewSetBgColor(UIView *self, SEL _cmd, UIColor *color) {
    if (gPrefPureBlackOLED && color && ![color isEqual:[UIColor blackColor]] &&
        LTIsOLEDEligibleView(self) && LTIsDarkOpaqueColor(color)) {
        objc_setAssociatedObject(self, kLTOrigBgKey, color, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (orig_viewSetBgColor) orig_viewSetBgColor(self, _cmd, [UIColor blackColor]);
        return;
    }
    if (orig_viewSetBgColor) orig_viewSetBgColor(self, _cmd, color);
}
static void LTApplyOLEDToViewTree(UIView *v, BOOL enable, NSInteger depth) {
    if (!v || depth > 8) return;
    BOOL isControlOrMedia = [v isKindOfClass:[UIControl class]] ||
                            [v isKindOfClass:[UILabel class]] ||
                            [v isKindOfClass:[UIImageView class]] ||
                            [v isKindOfClass:[UITextView class]] ||
                            [v isKindOfClass:[UITextField class]] ||
                            [v.layer isKindOfClass:[AVCaptureVideoPreviewLayer class]];
    if (!isControlOrMedia) {
        if (enable) {
            UIColor *bg = v.backgroundColor;
            if (bg && ![bg isEqual:[UIColor blackColor]] && LTIsDarkOpaqueColor(bg)) {
                if (!objc_getAssociatedObject(v, kLTOrigBgKey)) {
                    objc_setAssociatedObject(v, kLTOrigBgKey, bg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                }
                v.backgroundColor = [UIColor blackColor];
            }
        } else {
            UIColor *orig = objc_getAssociatedObject(v, kLTOrigBgKey);
            if (orig) {
                v.backgroundColor = orig;
                objc_setAssociatedObject(v, kLTOrigBgKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    }
    for (UIView *sub in v.subviews) {
        LTApplyOLEDToViewTree(sub, enable, depth + 1);
    }
}
static BOOL LTIsNormalAppWindow(UIWindow *w) {
    if (!w) return NO;
    if (w.windowLevel != UIWindowLevelNormal) return NO;
    NSString *cls = NSStringFromClass([w class]);
    if ([cls containsString:@"Keyboard"] || [cls containsString:@"TextEffects"] ||
        [cls containsString:@"StatusBar"] || [cls containsString:@"Overlay"]) {
        return NO;
    }
    return YES;
}

static void LTApplyWindowAppearance(UIWindow *w) {
    if (!LTIsNormalAppWindow(w)) return;
    if (LTPref(kPrefPureBlackOLED, NO)) {
        w.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        if (w.windowLevel == UIWindowLevelNormal && w.isKeyWindow) {
            w.backgroundColor = [UIColor blackColor];
            UIViewController *vc = w.rootViewController;
            while (vc) {
                if (vc.isViewLoaded) {
                    LTApplyOLEDToViewTree(vc.view, YES, 0);
                }
                vc = vc.presentedViewController;
            }
        }
    } else {
        w.overrideUserInterfaceStyle = UIUserInterfaceStyleUnspecified;
        if (w.windowLevel == UIWindowLevelNormal) {
            w.backgroundColor = nil;
            UIViewController *vc = w.rootViewController;
            while (vc) {
                if (vc.isViewLoaded) {
                    LTApplyOLEDToViewTree(vc.view, NO, 0);
                }
                vc = vc.presentedViewController;
            }
        }
    }
    NSInteger idx = LTIntPref(kPrefAccentIdx, 0);
    NSArray<UIColor *> *colors = LTAccentColors();
    if (idx > 0 && idx < (NSInteger)colors.count) {
        w.tintColor = colors[idx];
    } else {
        w.tintColor = nil;
    }
}

static void LTApplyAllWindowAppearance(void) {
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in ((UIWindowScene *)s).windows) {
                LTApplyWindowAppearance(w);
            }
        }
    }
}

static NSMutableArray<UILabel *> *sActiveBanners = nil;

static void LPRelayoutBanners(UIWindow *win) {
    if (!win || !sActiveBanners) return;
    CGFloat topInset = win.safeAreaInsets.top + 8;
    CGFloat w = MIN(win.bounds.size.width - 32, 360);
    CGFloat x = (win.bounds.size.width - w) / 2.0;
    [UIView animateWithDuration:0.20 animations:^{
        for (NSUInteger i = 0; i < sActiveBanners.count; i++) {
            UILabel *b = sActiveBanners[i];
            b.frame = CGRectMake(x, topInset + i * 46.0, w, 40);
        }
    }];
}

static void LPShowBanner(NSString *message, UIColor *bgColor) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *win = LTActiveWindow();
        if (!win) return;
        if (!sActiveBanners) sActiveBanners = [NSMutableArray array];

        // Keep stack capped at 5 visible banners
        while (sActiveBanners.count >= 5) {
            UILabel *oldest = sActiveBanners.lastObject;
            [sActiveBanners removeLastObject];
            [oldest removeFromSuperview];
        }

        UILabel *banner = [[UILabel alloc] init];
        banner.text = message;
        banner.textColor = UIColor.whiteColor;
        banner.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        banner.textAlignment = NSTextAlignmentCenter;
        banner.backgroundColor = bgColor ?: [UIColor colorWithRed:0.85 green:0.22 blue:0.22 alpha:0.95];
        banner.layer.cornerRadius = 18;
        banner.clipsToBounds = YES;
        banner.numberOfLines = 2;
        banner.userInteractionEnabled = NO;

        CGFloat w = MIN(win.bounds.size.width - 32, 360);
        banner.frame = CGRectMake((win.bounds.size.width - w) / 2.0, -60, w, 40);
        banner.alpha = 0;
        [win addSubview:banner];
        [sActiveBanners insertObject:banner atIndex:0];

        [UIView animateWithDuration:0.22 animations:^{
            banner.alpha = 1;
        }];
        LPRelayoutBanners(win);

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (![sActiveBanners containsObject:banner]) return;
            [UIView animateWithDuration:0.22 animations:^{
                banner.alpha = 0;
            } completion:^(BOOL f) {
                [sActiveBanners removeObject:banner];
                [banner removeFromSuperview];
                LPRelayoutBanners(LTActiveWindow());
            }];
        });
    });
}

static void LPShowDebugBanner(NSString *message, UIColor *bgColor) {
    if (!gPrefDebugBanners) return;
    LPShowBanner(message, bgColor);
}

// ------------------------------------------------------------
// 1. Telemetry / ad host blocker (local NSURLProtocol) & Ghost Mode
// ------------------------------------------------------------
static NSArray<NSString *> *LTBlockedHosts(void) {
    return @[
        @"appsflyersdk.com",
        @"vungle.com",
        @"moloco.com",
        @"adsmoloco.com",
        @"app-analytics-services.com",
        @"app-ads-services.com",
        @"sentry.locketcamera.com",
        @"analytics.locketcamera.com"
    ];
}

static BOOL LTIsBlockedHost(NSString *host) {
    if (!host.length || !LTPref(kPrefBlockAds, YES)) return NO;
    NSString *lower = host.lowercaseString;
    for (NSString *suffix in LTBlockedHosts()) {
        if ([lower isEqualToString:suffix] || [lower hasSuffix:[@"." stringByAppendingString:suffix]]) {
            return YES;
        }
    }
    return NO;
}

@interface LTBlockURLProtocol : NSURLProtocol
@end

@implementation LTBlockURLProtocol
+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    return LTIsBlockedHost(request.URL.host);
}
+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}
- (void)startLoading {
    NSError *err = [NSError errorWithDomain:NSURLErrorDomain
                                       code:NSURLErrorCancelled
                                   userInfo:@{NSLocalizedDescriptionKey: @"Blocked by LocketTools"}];
    [self.client URLProtocol:self didFailWithError:err];
}
- (void)stopLoading {}
@end

static void LTInjectProtocol(NSURLSessionConfiguration *cfg) {
    if (!cfg) return;
    NSMutableArray *protos = [NSMutableArray arrayWithArray:cfg.protocolClasses ?: @[]];
    if (![protos containsObject:[LTBlockURLProtocol class]]) {
        [protos insertObject:[LTBlockURLProtocol class] atIndex:0];
        cfg.protocolClasses = protos;
    }
}

static IMP orig_defaultCfg = NULL;
static NSURLSessionConfiguration *hook_defaultCfg(id self, SEL _cmd) {
    typedef NSURLSessionConfiguration *(*Fn)(id, SEL);
    NSURLSessionConfiguration *cfg = ((Fn)orig_defaultCfg)(self, _cmd);
    LTInjectProtocol(cfg);
    return cfg;
}

static IMP orig_ephemeralCfg = NULL;
static NSURLSessionConfiguration *hook_ephemeralCfg(id self, SEL _cmd) {
    typedef NSURLSessionConfiguration *(*Fn)(id, SEL);
    NSURLSessionConfiguration *cfg = ((Fn)orig_ephemeralCfg)(self, _cmd);
    LTInjectProtocol(cfg);
    return cfg;
}

static NSURLSessionDataTask *(*orig_dataTaskWithReq)(id, SEL, NSURLRequest *, void (^)(NSData *, NSURLResponse *, NSError *)) = NULL;
static NSURLSessionDataTask *hook_dataTaskWithReq(NSURLSession *self, SEL _cmd, NSURLRequest *req, void (^handler)(NSData *, NSURLResponse *, NSError *)) {
    if ([LPConfig shared].ghostModeEnabled && req.URL) {
        NSString *urlStr = req.URL.absoluteString ?: @"";
        for (NSString *frag in [LPConfig shared].ghostBlockedPathFragments) {
            if (frag.length > 0 && [urlStr rangeOfString:frag options:NSCaseInsensitiveSearch].location != NSNotFound) {
                if (handler) {
                    NSHTTPURLResponse *resp = [[NSHTTPURLResponse alloc] initWithURL:req.URL statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type": @"application/json"}];
                    NSData *empty = [@"{}" dataUsingEncoding:NSUTF8StringEncoding];
                    dispatch_async(dispatch_get_main_queue(), ^{ handler(empty, resp, nil); });
                }
                return [self dataTaskWithURL:[NSURL URLWithString:@"about:blank"]];
            }
        }
    }
    return orig_dataTaskWithReq ? orig_dataTaskWithReq(self, _cmd, req, handler) : nil;
}

// ------------------------------------------------------------
// 2. Review prompt & haptics suppression
// ------------------------------------------------------------
static void hook_noopReview(id self, SEL _cmd) {}
static void hook_noopReviewScene(id self, SEL _cmd, id scene) {}

static IMP orig_impact = NULL;
static void hook_impact(id self, SEL _cmd) {
    if (LTPref(kPrefMuteHaptics, NO)) return;
    typedef void (*Fn)(id, SEL);
    ((Fn)orig_impact)(self, _cmd);
}

static IMP orig_impactInt = NULL;
static void hook_impactInt(id self, SEL _cmd, CGFloat intensity) {
    if (LTPref(kPrefMuteHaptics, NO)) return;
    typedef void (*Fn)(id, SEL, CGFloat);
    ((Fn)orig_impactInt)(self, _cmd, intensity);
}

static IMP orig_notifHaptic = NULL;
static void hook_notifHaptic(id self, SEL _cmd, NSInteger type) {
    if (LTPref(kPrefMuteHaptics, NO)) return;
    typedef void (*Fn)(id, SEL, NSInteger);
    ((Fn)orig_notifHaptic)(self, _cmd, type);
}

static IMP orig_selHaptic = NULL;
static void hook_selHaptic(id self, SEL _cmd) {
    if (LTPref(kPrefMuteHaptics, NO)) return;
    typedef void (*Fn)(id, SEL);
    ((Fn)orig_selHaptic)(self, _cmd);
}

// ------------------------------------------------------------
// 3. Orientation lock & Notification preview shield
// ------------------------------------------------------------
static IMP orig_orient = NULL;
static UIInterfaceOrientationMask hook_orient(id self, SEL _cmd) {
    if (LTPref(kPrefPortraitLock, NO)) return UIInterfaceOrientationMaskPortrait;
    typedef UIInterfaceOrientationMask (*Fn)(id, SEL);
    return ((Fn)orig_orient)(self, _cmd);
}

static IMP orig_setNotifBody = NULL;
static void hook_setNotifBody(id self, SEL _cmd, NSString *body) {
    if (LTPref(kPrefNotifPrivacy, NO) && body.length) {
        body = @"New notification";
    }
    typedef void (*Fn)(id, SEL, NSString *);
    ((Fn)orig_setNotifBody)(self, _cmd, body);
}

// ------------------------------------------------------------
// 4. Camera helpers: one-shot back cam, mirror fix, torch, grid, level, auto-save, volume
// ------------------------------------------------------------
static __weak UIViewController *sCameraVC = nil;
static __weak AVCaptureSession *sActiveSession = nil;
static MPVolumeView *sHiddenVolumeView = nil;
static float sLastOutputVolume = -1.0f;
static BOOL sResettingVolume = NO;
static NSTimeInterval sLastVolumeTriggerTime = 0;
static NSTimeInterval sLastFailureBannerTime = 0;
static NSInteger gBackCamRetryCount = 0;

static BOOL gBackCamOneShotDone = NO;

static BOOL LTFiredViewOrControl(UIView *v) {
    if (!v || v.hidden || v.alpha < 0.05) return NO;
    if ([v isKindOfClass:[UIControl class]]) {
        UIControl *c = (UIControl *)v;
        if (c.allTargets.count > 0) {
            [c sendActionsForControlEvents:UIControlEventTouchDown];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [c sendActionsForControlEvents:UIControlEventTouchUpInside];
            });
            return YES;
        }
    }
    // Check subviews for a UIControl first
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:v];
    while (q.count > 0) {
        UIView *cur = q.firstObject;
        [q removeObjectAtIndex:0];
        if (cur != v && [cur isKindOfClass:[UIControl class]] && cur.userInteractionEnabled && !cur.hidden) {
            UIControl *sc = (UIControl *)cur;
            if (sc.allTargets.count > 0) {
                [sc sendActionsForControlEvents:UIControlEventTouchDown];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    [sc sendActionsForControlEvents:UIControlEventTouchUpInside];
                });
                return YES;
            }
        }
        // Check tap gesture recognizers via KVC _targets
        for (UIGestureRecognizer *gr in cur.gestureRecognizers) {
            if (([gr isKindOfClass:[UITapGestureRecognizer class]] || [gr isKindOfClass:[UILongPressGestureRecognizer class]]) && gr.enabled) {
                @try {
                    NSArray *targets = [gr valueForKey:@"_targets"];
                    for (id pair in targets) {
                        id target = [pair valueForKey:@"_target"];
                        SEL action = NULL;
                        Ivar aIv = class_getInstanceVariable(object_getClass(pair), "_action");
                        if (aIv) {
                            ptrdiff_t off = ivar_getOffset(aIv);
                            action = *(SEL *)((uint8_t *)(__bridge void *)pair + off);
                        }
                        if (!action) {
                            NSString *desc = [pair description] ?: @"";
                            NSRange r = [desc rangeOfString:@"action="];
                            if (r.location != NSNotFound) {
                                NSString *after = [desc substringFromIndex:r.location + r.length];
                                NSRange endR = [after rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@", )>"]];
                                NSString *selStr = (endR.location != NSNotFound) ? [after substringToIndex:endR.location] : after;
                                action = NSSelectorFromString(selStr);
                            }
                        }
                        if (target && action && [target respondsToSelector:action]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
                            if ([gr isKindOfClass:[UILongPressGestureRecognizer class]]) {
                                Method sm = class_getInstanceMethod([UIGestureRecognizer class], @selector(setState:));
                                void (*setSt)(id, SEL, UIGestureRecognizerState) = sm ? (void (*)(id, SEL, UIGestureRecognizerState))method_getImplementation(sm) : NULL;
                                if (setSt) setSt(gr, @selector(setState:), UIGestureRecognizerStateBegan);
                                [target performSelector:action withObject:gr];
                                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                                    if (setSt) setSt(gr, @selector(setState:), UIGestureRecognizerStateEnded);
                                    [target performSelector:action withObject:gr];
                                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                                        if (setSt) setSt(gr, @selector(setState:), UIGestureRecognizerStatePossible);
                                    });
                                });
                            } else {
                                [target performSelector:action withObject:gr];
                            }
#pragma clang diagnostic pop
                            return YES;
                        }
                    }
                } @catch (NSException *e) {}
            }
        }
        [q addObjectsFromArray:cur.subviews];
    }
    return NO;
}

static UISlider *LTFindSliderRecursively(UIView *root) {
    if (!root) return nil;
    if ([root isKindOfClass:[UISlider class]]) return (UISlider *)root;
    for (UIView *sub in root.subviews) {
        UISlider *s = LTFindSliderRecursively(sub);
        if (s) return s;
    }
    return nil;
}

static UIView *LTFindShutterInView(UIView *root, CGFloat winW, CGFloat winH, NSInteger *checkedOut) {
    if (!root || root.hidden || root.alpha < 0.05) return nil;
    UIControl *labeledMatch = nil;
    UIControl *geomControl = nil;
    CGFloat bestControlArea = 0;
    UIView *geomTapView = nil;
    CGFloat bestTapArea = 0;
    NSInteger checked = 0;

    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    while (queue.count > 0) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05) continue;

        CGRect f = [v convertRect:v.bounds toView:root];
        CGFloat minDim = MIN(f.size.width, f.size.height);
        CGFloat maxDim = MAX(f.size.width, f.size.height);
        BOOL roughlySquare = maxDim > 0 && (minDim / maxDim) > 0.70;
        BOOL shutterSized = (minDim >= 44.0 && maxDim <= 145.0);
        BOOL lowerCenter = (CGRectGetMidY(f) > winH * 0.48 && CGRectGetMidY(f) < winH * 0.94 &&
                            fabs(CGRectGetMidX(f) - winW * 0.5) < winW * 0.25);

        if ([v isKindOfClass:[UIControl class]] && v.userInteractionEnabled) {
            checked++;
            NSString *lbl = [[NSString stringWithFormat:@"%@ %@", v.accessibilityLabel ?: @"", v.accessibilityIdentifier ?: @""] lowercaseString];
            BOOL isExcluded = ([lbl containsString:@"flip"] || [lbl containsString:@"switch"] ||
                               [lbl containsString:@"flash"] || [lbl containsString:@"gallery"] ||
                               [lbl containsString:@"setting"] || [lbl containsString:@"close"] ||
                               [lbl containsString:@"history"] || [lbl containsString:@"profile"]);
            if (!isExcluded && ([lbl containsString:@"capture"] || [lbl containsString:@"shutter"] ||
                                [lbl containsString:@"take photo"] || [lbl containsString:@"take picture"])) {
                labeledMatch = (UIControl *)v;
            }
            if (!isExcluded && roughlySquare && shutterSized && lowerCenter) {
                CGFloat area = f.size.width * f.size.height;
                if (area > bestControlArea) {
                    bestControlArea = area;
                    geomControl = (UIControl *)v;
                }
            }
        } else if (roughlySquare && shutterSized && lowerCenter && v.gestureRecognizers.count > 0) {
            for (UIGestureRecognizer *gr in v.gestureRecognizers) {
                if ([gr isKindOfClass:[UITapGestureRecognizer class]] && gr.enabled) {
                    CGFloat area = f.size.width * f.size.height;
                    if (area > bestTapArea) {
                        bestTapArea = area;
                        geomTapView = v;
                    }
                    break;
                }
            }
        }
        [queue addObjectsFromArray:v.subviews];
    }
    if (checkedOut) *checkedOut = checked;
    return labeledMatch ?: geomControl ?: geomTapView;
}

static UIControl *LTFindFlipCameraButtonInView(UIView *root) {
    if (!root || root.hidden || root.alpha < 0.05) return nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    while (queue.count > 0) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05) continue;
        if ([v isKindOfClass:[UIControl class]] && v.userInteractionEnabled) {
            NSString *lbl = [[NSString stringWithFormat:@"%@ %@", v.accessibilityLabel ?: @"", v.accessibilityIdentifier ?: @""] lowercaseString];
            if ([lbl containsString:@"flip"] || [lbl containsString:@"switch camera"] ||
                [lbl containsString:@"rotate"] || [lbl containsString:@"reverse"] ||
                [lbl containsString:@"front camera"] || [lbl containsString:@"rear camera"] ||
                [lbl containsString:@"back camera"]) {
                return (UIControl *)v;
            }
        }
        [queue addObjectsFromArray:v.subviews];
    }
    return nil;
}

static AVCaptureDevice *LTFindActiveBackCamera(void) {
    return [AVCaptureDevice defaultDeviceWithDeviceType:AVCaptureDeviceTypeBuiltInWideAngleCamera
                                              mediaType:AVMediaTypeVideo
                                               position:AVCaptureDevicePositionBack]
        ?: [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
}

static AVCaptureDevice *LTFindActiveCaptureDevice(void) {
    AVCaptureSession *sess = sActiveSession;
    if (sess) {
        for (AVCaptureInput *inp in sess.inputs) {
            if ([inp isKindOfClass:[AVCaptureDeviceInput class]]) {
                AVCaptureDevice *d = ((AVCaptureDeviceInput *)inp).device;
                if ([d hasMediaType:AVMediaTypeVideo]) return d;
            }
        }
    }
    return LTFindActiveBackCamera();
}

@interface LPVolumeObserver : NSObject
@property (nonatomic, assign) BOOL observing;
+ (instancetype)shared;
- (void)start;
@end

@implementation LPVolumeObserver
+ (instancetype)shared {
    static LPVolumeObserver *inst;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ inst = [[LPVolumeObserver alloc] init]; });
    return inst;
}
- (void)start {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *w = LTActiveWindow();
        if (!sHiddenVolumeView) {
            sHiddenVolumeView = [[MPVolumeView alloc] initWithFrame:CGRectMake(-1000, -1000, 100, 40)];
            sHiddenVolumeView.alpha = 0.02;
            sHiddenVolumeView.hidden = NO;
            sHiddenVolumeView.userInteractionEnabled = NO;
        }
        if (w && sHiddenVolumeView.superview != w) {
            [w addSubview:sHiddenVolumeView];
        }
        // Do NOT overwrite Locket's AVAudioSession category (PlayAndRecord/Record);
        // activate only when no other audio is playing so volume buttons control Media instead of Ringer.
        AVAudioSession *sess = [AVAudioSession sharedInstance];
        if (!sess.isOtherAudioPlaying) {
            [sess setActive:YES error:nil];
        }
        float current = sess.outputVolume;
        if (current <= 0.01f || current >= 0.99f) {
            [self resetVolumeSliderTo:0.5f];
            sLastOutputVolume = 0.5f;
        } else {
            sLastOutputVolume = current;
        }

        if (!self.observing) {
            self.observing = YES;
            [sess addObserver:self forKeyPath:@"outputVolume" options:(NSKeyValueObservingOptionNew | NSKeyValueObservingOptionOld) context:NULL];
            [[NSNotificationCenter defaultCenter] addObserver:self
                                                     selector:@selector(handleSystemVolumeNotification:)
                                                         name:@"AVSystemController_SystemVolumeDidChangeNotification"
                                                       object:nil];
        }
    });
}
- (void)resetVolumeSliderTo:(float)target {
    if (!sHiddenVolumeView) {
        LPShowDebugBanner(@"VOL rst: no MPVolumeView!", nil);
        return;
    }
    UISlider *slider = LTFindSliderRecursively(sHiddenVolumeView);
    if (!slider) {
        LPShowDebugBanner(@"VOL rst: no UISlider!", nil);
        return;
    }
    float before = slider.value;
    sResettingVolume = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        [slider setValue:target animated:NO];
        LPShowDebugBanner([NSString stringWithFormat:@"VOL rst: %.2f->%.2f (win=%d)", before, slider.value, sHiddenVolumeView.window != nil],
                     [UIColor colorWithWhite:0.12 alpha:0.95]);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.20 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            sResettingVolume = NO;
        });
    });
}
static BOOL sVolHoldingShutter = NO;
static NSUInteger sVolHoldGen = 0;
static UILongPressGestureRecognizer *sHeldLongPress = nil;
static id sHeldTarget = nil;
static SEL sHeldAction = NULL;

static void LTInvokeLongPressState(UILongPressGestureRecognizer *gr, id target, SEL action, UIGestureRecognizerState st) {
    if (!gr || !target || !action || ![target respondsToSelector:action]) return;
    Method sm = class_getInstanceMethod([UIGestureRecognizer class], @selector(setState:));
    if (sm) {
        void (*setSt)(id, SEL, UIGestureRecognizerState) = (void (*)(id, SEL, UIGestureRecognizerState))method_getImplementation(sm);
        setSt(gr, @selector(setState:), st);
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
    [target performSelector:action withObject:gr];
#pragma clang diagnostic pop
}

- (void)scheduleShutterRelease {
    sVolHoldGen++;
    NSUInteger gen = sVolHoldGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.42 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gen != sVolHoldGen || !sVolHoldingShutter) return;
        sVolHoldingShutter = NO;
        UILongPressGestureRecognizer *gr = sHeldLongPress;
        id tgt = sHeldTarget;
        SEL act = sHeldAction;
        sHeldLongPress = nil;
        sHeldTarget = nil;
        sHeldAction = NULL;
        if (gr && tgt && act) {
            LTInvokeLongPressState(gr, tgt, act, UIGestureRecognizerStateEnded);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                Method sm = class_getInstanceMethod([UIGestureRecognizer class], @selector(setState:));
                if (sm) {
                    void (*setSt)(id, SEL, UIGestureRecognizerState) = (void (*)(id, SEL, UIGestureRecognizerState))method_getImplementation(sm);
                    setSt(gr, @selector(setState:), UIGestureRecognizerStatePossible);
                }
            });
        }
    });
}

- (void)triggerCapture {
    UIWindow *w = LTActiveWindow();
    if (!w) return;
    UIViewController *cam = sCameraVC ?: LTFindCameraVC(w.rootViewController);
    if (!cam) return;

    // Never re-trigger capture while the Send preview is already visible (prevents accidental auto-send)
    id sendObj = LPIvarObject(cam, "sendControlsView");
    if ([sendObj isKindOfClass:[UIView class]] && !((UIView *)sendObj).hidden && ((UIView *)sendObj).alpha > 0.1) {
        return;
    }

    // If already holding the shutter (long-press video recording), just extend the release timer
    if (sVolHoldingShutter) {
        [self scheduleShutterRelease];
        return;
    }

    id cb = LPIvarObject(cam, "captureButton");
    if ([cb isKindOfClass:[UIView class]]) {
        for (UIGestureRecognizer *gr in ((UIView *)cb).gestureRecognizers) {
            if ([gr isKindOfClass:[UILongPressGestureRecognizer class]] && gr.enabled) {
                @try {
                    NSArray *targets = [gr valueForKey:@"_targets"];
                    for (id pair in targets) {
                        id target = [pair valueForKey:@"_target"];
                        SEL action = NULL;
                        Ivar aIv = class_getInstanceVariable(object_getClass(pair), "_action");
                        if (aIv) {
                            ptrdiff_t off = ivar_getOffset(aIv);
                            action = *(SEL *)((uint8_t *)(__bridge void *)pair + off);
                        }
                        if (target && action && [target respondsToSelector:action]) {
                            sVolHoldingShutter = YES;
                            sHeldLongPress = (UILongPressGestureRecognizer *)gr;
                            sHeldTarget = target;
                            sHeldAction = action;
                            LTInvokeLongPressState(sHeldLongPress, target, action, UIGestureRecognizerStateBegan);
                            [self scheduleShutterRelease];
                            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
                            return;
                        }
                    }
                } @catch (NSException *e) {}
            }
        }
        if (LTFiredViewOrControl((UIView *)cb)) {
            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
            return;
        }
    }
    NSArray<NSString *> *fallbacks = @[@"primaryCameraButton", @"captureButtonContainer"];
    for (NSString *ivn in fallbacks) {
        id obj = LPIvarObject(cam, ivn.UTF8String);
        if ([obj isKindOfClass:[UIView class]] && LTFiredViewOrControl((UIView *)obj)) {
            [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
            return;
        }
    }
}
- (void)adjustZoomDelta:(float)delta {
    AVCaptureDevice *dev = LTFindActiveCaptureDevice();
    if (!dev) {
        LPShowDebugBanner(@"VOL zoom: dev=nil", nil);
        return;
    }
    NSError *err = nil;
    if ([dev lockForConfiguration:&err]) {
        CGFloat minZ = dev.minAvailableVideoZoomFactor;
        CGFloat maxZ = MIN(dev.maxAvailableVideoZoomFactor, 8.0);
        CGFloat oldZ = dev.videoZoomFactor;
        CGFloat nextZ = MAX(minZ, MIN(maxZ, oldZ + delta));
        dev.videoZoomFactor = nextZ;
        [dev unlockForConfiguration];
        LPShowDebugBanner([NSString stringWithFormat:@"VOL zoom: %.2f->%.2f (%.1f-%.1f) step=%.2f", oldZ, nextZ, minZ, maxZ, delta],
                     [UIColor colorWithWhite:0.12 alpha:0.95]);
    } else {
        LPShowDebugBanner([NSString stringWithFormat:@"VOL zoom lock err: %@", err.localizedDescription ?: @"nil"], nil);
    }
}
- (void)handleVolumeDelta:(float)diff oldVol:(float)oldVol {
    if (sResettingVolume) return;
    UIApplicationState appState = [UIApplication sharedApplication].applicationState;
    LPVolumeMode mode = [LPConfig shared].volumeMode;
    if (appState != UIApplicationStateActive) {
        LPShowDebugBanner([NSString stringWithFormat:@"VOL skip: appState=%ld", (long)appState],
                     [UIColor colorWithWhite:0.12 alpha:0.95]);
        return;
    }
    if (mode == LPVolumeModeOff) return;

    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    NSTimeInterval minGap = (mode == LPVolumeModeCapture) ? 0.08 : 0.12;
    if (now - sLastVolumeTriggerTime < minGap) return;
    sLastVolumeTriggerTime = now;
    LPShowDebugBanner([NSString stringWithFormat:@"VOL act: m=%ld d=%.3f sess=%d", (long)mode, diff, sActiveSession != nil],
                 [UIColor colorWithWhite:0.12 alpha:0.95]);

    dispatch_async(dispatch_get_main_queue(), ^{
        if (mode == LPVolumeModeCapture) {
            [self triggerCapture];
        } else if (mode == LPVolumeModeZoom) {
            float step = [LPConfig shared].volumeZoomStep;
            [self adjustZoomDelta:(diff >= 0 ? step : -step)];
        }
    });

    float baseline = 0.5f;
    sLastOutputVolume = baseline;
    [self resetVolumeSliderTo:baseline];
}
- (void)handleSystemVolumeNotification:(NSNotification *)n {
    if (sResettingVolume) return;
    NSDictionary *info = n.userInfo;
    NSString *reason = info[@"AVSystemController_AudioVolumeChangeReasonNotificationParameter"];
    NSNumber *volNum = info[@"AVSystemController_AudioVolumeNotificationParameter"];
    if ([LPConfig shared].volumeMode != LPVolumeModeOff) {
        LPShowDebugBanner([NSString stringWithFormat:@"VOL notif: r=%@ v=%@", reason ?: @"nil", volNum ?: @"nil"],
                     [UIColor colorWithWhite:0.12 alpha:0.95]);
    }
    if (reason && ![reason isEqualToString:@"ExplicitVolumeChange"]) return;
    if (!volNum) return;
    float newVol = volNum.floatValue;
    float oldVol = sLastOutputVolume >= 0 ? sLastOutputVolume : 0.5f;
    float diff = newVol - oldVol;
    if (fabsf(diff) < 0.0001f) diff = (newVol <= 0.01f) ? -0.05f : 0.05f;
    [self handleVolumeDelta:diff oldVol:oldVol];
}
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (![keyPath isEqualToString:@"outputVolume"] || sResettingVolume) return;
    float newVol = [change[NSKeyValueChangeNewKey] floatValue];
    id oldObj = change[NSKeyValueChangeOldKey];
    float oldVol = ([oldObj isKindOfClass:[NSNumber class]]) ? [oldObj floatValue] : sLastOutputVolume;
    float diff = newVol - oldVol;
    if ([LPConfig shared].volumeMode != LPVolumeModeOff) {
        LPShowDebugBanner([NSString stringWithFormat:@"VOL kvo: %.2f->%.2f app=%ld", oldVol, newVol, (long)[UIApplication sharedApplication].applicationState],
                     [UIColor colorWithWhite:0.12 alpha:0.95]);
    }
    if (fabsf(diff) < 0.001f) return;
    [self handleVolumeDelta:diff oldVol:oldVol];
}
@end

static void LTApplyTorch(BOOL enable) {
    AVCaptureSession *sess = sActiveSession;
    if (!sess) return;
    AVCaptureDevice *dev = nil;
    for (AVCaptureInput *inp in sess.inputs) {
        if ([inp isKindOfClass:[AVCaptureDeviceInput class]]) {
            AVCaptureDeviceInput *di = (AVCaptureDeviceInput *)inp;
            if ([di.device hasMediaType:AVMediaTypeVideo] && di.device.position == AVCaptureDevicePositionBack && di.device.hasTorch) {
                dev = di.device;
                break;
            }
        }
    }
    if (!dev) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        NSError *err = nil;
        if ([dev lockForConfiguration:&err]) {
            AVCaptureTorchMode target = enable ? AVCaptureTorchModeOn : AVCaptureTorchModeOff;
            if ([dev isTorchModeSupported:target]) {
                if (enable && [dev respondsToSelector:@selector(setTorchModeOnWithLevel:error:)]) {
                    [dev setTorchModeOnWithLevel:1.0 error:nil];
                } else {
                    dev.torchMode = target;
                }
            }
            [dev unlockForConfiguration];
        }
    });
}

static BOOL LTSessionIsOnBackCamera(AVCaptureSession *session) {
    if (!session) return NO;
    for (AVCaptureInput *inp in session.inputs) {
        if ([inp isKindOfClass:[AVCaptureDeviceInput class]]) {
            AVCaptureDeviceInput *di = (AVCaptureDeviceInput *)inp;
            if ([di.device hasMediaType:AVMediaTypeVideo]) {
                return (di.device.position == AVCaptureDevicePositionBack);
            }
        }
    }
    return NO;
}

static void LTSwapSessionToBackCamera(AVCaptureSession *targetSess) {
    if (!targetSess) return;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        AVCaptureDeviceInput *frontInput = nil;
        for (AVCaptureInput *inp in targetSess.inputs) {
            if ([inp isKindOfClass:[AVCaptureDeviceInput class]]) {
                AVCaptureDeviceInput *di = (AVCaptureDeviceInput *)inp;
                if ([di.device hasMediaType:AVMediaTypeVideo] && di.device.position == AVCaptureDevicePositionFront) {
                    frontInput = di;
                    break;
                }
            }
        }
        if (!frontInput) return;
        AVCaptureDevice *backDev = LTFindActiveBackCamera();
        if (!backDev || backDev.position != AVCaptureDevicePositionBack) return;
        NSError *err = nil;
        AVCaptureDeviceInput *backInput = [AVCaptureDeviceInput deviceInputWithDevice:backDev error:&err];
        if (!backInput || err) return;
        [targetSess beginConfiguration];
        [targetSess removeInput:frontInput];
        if ([targetSess canAddInput:backInput]) {
            [targetSess addInput:backInput];
            gBackCamOneShotDone = YES;
        } else {
            [targetSess addInput:frontInput];
        }
        [targetSess commitConfiguration];
        // Ensure back camera preview/capture connections are unmirrored
        for (AVCaptureOutput *out in targetSess.outputs) {
            for (AVCaptureConnection *conn in out.connections) {
                if (conn.isVideoMirroringSupported && conn.isVideoMirrored) {
                    conn.automaticallyAdjustsVideoMirroring = NO;
                    conn.videoMirrored = NO;
                }
            }
        }
    });
}

// Back camera switch via exact flipCameraButton ivar (verified against session input), falling back to direct swap
static void LTAttemptInitialBackCamFlip(AVCaptureSession *session) {
    if (!LTPref(kPrefBackCam, NO) || gBackCamOneShotDone) return;
    AVCaptureSession *targetSess = sActiveSession ?: session;
    if (LTSessionIsOnBackCamera(targetSess)) {
        gBackCamOneShotDone = YES;
        return;
    }
    if (gBackCamRetryCount >= 6) return;
    gBackCamRetryCount++;

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.40 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gBackCamOneShotDone || !LTPref(kPrefBackCam, NO)) return;
        AVCaptureSession *sess = sActiveSession ?: targetSess;
        if (LTSessionIsOnBackCamera(sess)) {
            gBackCamOneShotDone = YES;
            return;
        }

        UIWindow *w = LTActiveWindow();
        UIViewController *cam = sCameraVC ?: LTFindCameraVC(w.rootViewController);
        id flipObj = cam ? LPIvarObject(cam, "flipCameraButton") : nil;
        BOOL fired = NO;
        if ([flipObj isKindOfClass:[UIView class]]) {
            fired = LTFiredViewOrControl((UIView *)flipObj);
        }
        if (!fired) {
            UIControl *flipBtn = LTFindFlipCameraButtonInView(w);
            if (flipBtn) {
                [flipBtn sendActionsForControlEvents:UIControlEventTouchUpInside];
                fired = YES;
            }
        }

        if (fired) {
            // Verify after 0.45s that the session actually switched to Back (CaptureActor ignores early taps)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                AVCaptureSession *checkSess = sActiveSession ?: sess;
                if (LTSessionIsOnBackCamera(checkSess)) {
                    gBackCamOneShotDone = YES;
                    if (LTPref(kPrefTorchHold, NO)) {
                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                            if (LTPref(kPrefTorchHold, NO) && LTSessionIsOnBackCamera(sActiveSession)) {
                                LTApplyTorch(YES);
                            }
                        });
                    }
                } else if (gBackCamRetryCount < 3) {
                    LTAttemptInitialBackCamFlip(checkSess);
                } else {
                    LTSwapSessionToBackCamera(checkSess);
                }
            });
        } else if (gBackCamRetryCount < 4) {
            LTAttemptInitialBackCamFlip(sess);
        } else {
            LTSwapSessionToBackCamera(sess);
        }
    });
}

// Prevent mirrored capture/preview when the active input is actually the back camera
static IMP orig_setVideoMirrored = NULL;
static void hook_setVideoMirrored(AVCaptureConnection *self, SEL _cmd, BOOL mirrored) {
    if (mirrored && LTPref(kPrefBackCam, NO)) {
        for (AVCaptureInputPort *port in self.inputPorts) {
            if ([port.input isKindOfClass:[AVCaptureDeviceInput class]]) {
                AVCaptureDeviceInput *di = (AVCaptureDeviceInput *)port.input;
                if (di.device.position == AVCaptureDevicePositionBack) {
                    mirrored = NO;
                    break;
                }
            }
        }
    }
    typedef void (*Fn)(id, SEL, BOOL);
    if (orig_setVideoMirrored) ((Fn)orig_setVideoMirrored)(self, _cmd, mirrored);
}

static BOOL gDidSilentBackSwap = NO;
static IMP orig_addInput = NULL;
static void hook_addInput(AVCaptureSession *self, SEL _cmd, AVCaptureInput *input) {
    sActiveSession = self;
    typedef void (*Fn)(id, SEL, AVCaptureInput *);
    if (LTPref(kPrefBackCam, NO) && !gBackCamOneShotDone && [input isKindOfClass:[AVCaptureDeviceInput class]]) {
        AVCaptureDeviceInput *di = (AVCaptureDeviceInput *)input;
        if ([di.device hasMediaType:AVMediaTypeVideo] && di.device.position == AVCaptureDevicePositionFront) {
            AVCaptureDevice *backDev = LTFindActiveBackCamera();
            if (backDev && backDev.position == AVCaptureDevicePositionBack) {
                NSError *err = nil;
                AVCaptureDeviceInput *backInput = [AVCaptureDeviceInput deviceInputWithDevice:backDev error:&err];
                if (backInput && !err) {
                    gBackCamOneShotDone = YES;
                    gDidSilentBackSwap = YES;
                    ((Fn)orig_addInput)(self, _cmd, backInput);
                    // Sync CaptureActor UI state to Back after session settles
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                        if (!gDidSilentBackSwap || !LTPref(kPrefBackCam, NO)) return;
                        gDidSilentBackSwap = NO;
                        UIWindow *w = LTActiveWindow();
                        UIViewController *cam = sCameraVC ?: LTFindCameraVC(w.rootViewController);
                        if (!cam) return;
                        Ivar iv = class_getInstanceVariable([cam class], "flipCameraButton");
                        if (!iv) return;
                        id btn = object_getIvar(cam, iv);
                        if (btn && [btn isKindOfClass:[UIView class]]) {
                            LTFiredViewOrControl((UIView *)btn);
                        }
                    });
                    return;
                }
            }
        }
    }
    if (orig_addInput) ((Fn)orig_addInput)(self, _cmd, input);
}

static IMP orig_startRunning = NULL;
static void hook_startRunning(AVCaptureSession *self, SEL _cmd) {
    sActiveSession = self;
    typedef void (*Fn)(id, SEL);
    ((Fn)orig_startRunning)(self, _cmd);
    LTAttemptInitialBackCamFlip(self);
    if (LTPref(kPrefTorchHold, NO) && (!LTPref(kPrefBackCam, NO) || gBackCamOneShotDone)) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (LTPref(kPrefTorchHold, NO) && LTSessionIsOnBackCamera(sActiveSession)) {
                LTApplyTorch(YES);
            }
        });
    }
}

@interface LTLevelTracker : NSObject
@property (nonatomic, strong) CMMotionManager *mgr;
@property (nonatomic, assign) double rollAngle;
@property (nonatomic, assign) BOOL running;
+ (instancetype)shared;
- (void)syncState;
@end

@implementation LTLevelTracker
+ (instancetype)shared {
    static LTLevelTracker *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        inst = [LTLevelTracker new];
        inst.mgr = [CMMotionManager new];
        inst.mgr.deviceMotionUpdateInterval = 1.0 / 30.0;
    });
    return inst;
}
- (void)syncState {
    BOOL want = LTPref(kPrefCamLevel, NO);
    if (want && !self.running && self.mgr.deviceMotionAvailable) {
        self.running = YES;
        __weak typeof(self) ws = self;
        [self.mgr startDeviceMotionUpdatesToQueue:[NSOperationQueue mainQueue] withHandler:^(CMDeviceMotion *motion, NSError *error) {
            if (!motion) return;
            double nextRoll = atan2(motion.gravity.x, -motion.gravity.y);
            if (fabs(nextRoll - ws.rollAngle) < 0.002) return;
            ws.rollAngle = nextRoll;
            [[NSNotificationCenter defaultCenter] postNotificationName:@"LTLevelDidUpdate" object:nil];
        }];
    } else if (!want && self.running) {
        self.running = NO;
        [self.mgr stopDeviceMotionUpdates];
    }
}
@end

static const void *kGridLayerKey  = &kGridLayerKey;
static const void *kLevelLayerKey = &kLevelLayerKey;
static const void *kLevelObsKey   = &kLevelObsKey;
static const void *kLevelSnapKey  = &kLevelSnapKey;

static void LTUpdateLevelLayer(AVCaptureVideoPreviewLayer *layer) {
    CAShapeLayer *level = objc_getAssociatedObject(layer, kLevelLayerKey);
    if (!LTPref(kPrefCamLevel, NO)) {
        if (level && level.opacity > 0.0f) {
            [CATransaction begin];
            [CATransaction setAnimationDuration:0.18];
            level.opacity = 0.0f;
            [CATransaction commit];
        }
        return;
    }
    if (!level) {
        level = [CAShapeLayer layer];
        level.lineWidth = 1.6;
        level.lineCap = kCALineCapRound;
        level.fillColor = UIColor.clearColor.CGColor;
        level.zPosition = 9999;
        level.opacity = 0.0f;
        [layer addSublayer:level];
        objc_setAssociatedObject(layer, kLevelLayerKey, level, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        __weak AVCaptureVideoPreviewLayer *wl = layer;
        id obs = [[NSNotificationCenter defaultCenter] addObserverForName:@"LTLevelDidUpdate"
                                                                   object:nil
                                                                    queue:[NSOperationQueue mainQueue]
                                                               usingBlock:^(NSNotification *n) {
            if (wl) LTUpdateLevelLayer(wl);
        }];
        objc_setAssociatedObject(layer, kLevelObsKey, obs, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    double angle = [LTLevelTracker shared].rollAngle;
    // Nearest 90-degree cardinal axis (supports portrait 0/180 and landscape +-90)
    double nearestIdx = round(angle / M_PI_2);
    double nearest = nearestIdx * M_PI_2;
    double delta = angle - nearest;
    double absDeg = fabs(delta) * (180.0 / M_PI);

    // Only show when near portrait or landscape (within 10 degrees) with smooth fade
    if (absDeg > 10.0) {
        if (level.opacity > 0.0f) {
            [CATransaction begin];
            [CATransaction setAnimationDuration:0.18];
            level.opacity = 0.0f;
            [CATransaction commit];
        }
        objc_setAssociatedObject(layer, kLevelSnapKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }

    BOOL snapped = (absDeg <= 1.2);
    BOOL wasSnapped = [objc_getAssociatedObject(layer, kLevelSnapKey) boolValue];
    if (snapped && !wasSnapped) {
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
    }
    objc_setAssociatedObject(layer, kLevelSnapKey, @(snapped), OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    if (level.opacity < 1.0f) {
        [CATransaction begin];
        [CATransaction setAnimationDuration:0.18];
        level.opacity = 1.0f;
        [CATransaction commit];
    }
    CGRect b = layer.bounds;
    level.frame = b;

    CGFloat cx = CGRectGetMidX(b), cy = CGRectGetMidY(b);
    CGFloat minSide = MIN(b.size.width, b.size.height);
    CGFloat centerHalf = minSide * 0.16;
    CGFloat gap = snapped ? 0.0 : 6.0;
    CGFloat tickLen = MAX(14.0, minSide * 0.055);
    CGFloat tickInner = centerHalf + gap;
    CGFloat tickOuter = tickInner + tickLen;

    // Base axis matches current cardinal orientation (horizontal in portrait, vertical in landscape)
    double baseAngle = nearest;
    double drawAngle = snapped ? baseAngle : (baseAngle + delta);

    CGFloat bx = cos(baseAngle), by = sin(baseAngle);
    CGFloat dx = cos(drawAngle) * centerHalf;
    CGFloat dy = sin(drawAngle) * centerHalf;

    level.strokeColor = snapped
        ? [UIColor colorWithRed:1.0 green:0.84 blue:0.04 alpha:0.98].CGColor
        : [UIColor colorWithWhite:1.0 alpha:0.92].CGColor;

    UIBezierPath *p = [UIBezierPath bezierPath];
    // Rotating center balance line
    [p moveToPoint:CGPointMake(cx - dx, cy - dy)];
    [p addLineToPoint:CGPointMake(cx + dx, cy + dy)];

    // Two short fixed side reference ticks (matching native iOS Camera horizon indicator)
    if (!snapped) {
        [p moveToPoint:CGPointMake(cx - bx * tickOuter, cy - by * tickOuter)];
        [p addLineToPoint:CGPointMake(cx - bx * tickInner, cy - by * tickInner)];
        [p moveToPoint:CGPointMake(cx + bx * tickInner, cy + by * tickInner)];
        [p addLineToPoint:CGPointMake(cx + bx * tickOuter, cy + by * tickOuter)];
    } else {
        // Seamlessly extend into one solid yellow level line when snapped
        [p moveToPoint:CGPointMake(cx - bx * tickOuter, cy - by * tickOuter)];
        [p addLineToPoint:CGPointMake(cx + bx * tickOuter, cy + by * tickOuter)];
    }
    level.path = p.CGPath;
}

static const void *kOrigGravityKey = &kOrigGravityKey;
static NSHashTable<AVCaptureVideoPreviewLayer *> *gPreviewLayers = nil;

static void LTApplyPreviewOverlays(AVCaptureVideoPreviewLayer *layer) {
    if (!layer) return;
    if (!objc_getAssociatedObject(layer, kOrigGravityKey) && layer.videoGravity) {
        objc_setAssociatedObject(layer, kOrigGravityKey, layer.videoGravity, OBJC_ASSOCIATION_COPY_NONATOMIC);
    }
    if (LTPref(kPrefFullPhotoFit, NO)) {
        layer.videoGravity = AVLayerVideoGravityResizeAspect;
    } else {
        NSString *origGravity = objc_getAssociatedObject(layer, kOrigGravityKey);
        layer.videoGravity = origGravity ?: AVLayerVideoGravityResizeAspectFill;
    }

    CAShapeLayer *grid = objc_getAssociatedObject(layer, kGridLayerKey);
    if (LTPref(kPrefCamGrid, NO)) {
        if (!grid) {
            grid = [CAShapeLayer layer];
            grid.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.45].CGColor;
            grid.lineWidth = 0.75;
            grid.fillColor = UIColor.clearColor.CGColor;
            grid.zPosition = 9998;
            [layer addSublayer:grid];
            objc_setAssociatedObject(layer, kGridLayerKey, grid, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        grid.hidden = NO;
        CGRect b = layer.bounds;
        grid.frame = b;
        UIBezierPath *p = [UIBezierPath bezierPath];
        CGFloat w = b.size.width, h = b.size.height;
        [p moveToPoint:CGPointMake(w / 3.0, 0)];         [p addLineToPoint:CGPointMake(w / 3.0, h)];
        [p moveToPoint:CGPointMake(w * 2.0 / 3.0, 0)];   [p addLineToPoint:CGPointMake(w * 2.0 / 3.0, h)];
        [p moveToPoint:CGPointMake(0, h / 3.0)];         [p addLineToPoint:CGPointMake(w, h / 3.0)];
        [p moveToPoint:CGPointMake(0, h * 2.0 / 3.0)];   [p addLineToPoint:CGPointMake(w, h * 2.0 / 3.0)];
        grid.path = p.CGPath;
    } else {
        grid.hidden = YES;
    }

    [[LTLevelTracker shared] syncState];
    LTUpdateLevelLayer(layer);
}

static void LTRefreshAllPreviewLayers(void) {
    for (AVCaptureVideoPreviewLayer *layer in gPreviewLayers.allObjects) {
        LTApplyPreviewOverlays(layer);
        [layer setNeedsLayout];
        [layer layoutIfNeeded];
    }
}

static IMP orig_previewLayout = NULL;
static void hook_previewLayout(AVCaptureVideoPreviewLayer *self, SEL _cmd) {
    typedef void (*Fn)(id, SEL);
    ((Fn)orig_previewLayout)(self, _cmd);

    if (!gPreviewLayers) {
        gPreviewLayers = [NSHashTable weakObjectsHashTable];
    }
    [gPreviewLayers addObject:self];
    LTApplyPreviewOverlays(self);
}

static NSUInteger gLastSavedHash = 0;
static NSMutableSet<NSString *> *sSwizzledPhotoDelegates = nil;
static NSMutableDictionary<NSString *, NSValue *> *sOrigDidFinishMap = nil;
static void LTSaveDataToPhotos(NSData *data);

static void hook_didFinishPhoto(id self, SEL _cmd, AVCapturePhotoOutput *output, AVCapturePhoto *photo, NSError *error) {
    NSString *clsName = NSStringFromClass([self class]);
    NSValue *val = sOrigDidFinishMap[clsName];
    if (val) {
        typedef void (*OrigFn)(id, SEL, AVCapturePhotoOutput *, AVCapturePhoto *, NSError *);
        OrigFn fn = (OrigFn)val.pointerValue;
        if (fn) fn(self, _cmd, output, photo, error);
    }
    if (LTPref(kPrefAutoSave, NO) && !error && photo) {
        NSData *data = [photo fileDataRepresentation];
        if (!data.length) {
            CGImageRef cg = [photo CGImageRepresentation];
            if (cg) {
                UIImage *img = [UIImage imageWithCGImage:cg];
                NSInteger qPct = [[NSUserDefaults standardUserDefaults] objectForKey:kPrefJpegQualityPct]
                    ? LTIntPref(kPrefJpegQualityPct, 100) : 100;
                data = UIImageJPEGRepresentation(img, MAX(0.0, MIN(1.0, qPct / 100.0)));
            }
        }
        if (data.length) {
            NSUInteger sampleLen = MIN(data.length, (NSUInteger)64);
            NSData *head = [data subdataWithRange:NSMakeRange(0, sampleLen)];
            NSUInteger h = head.hash ^ data.length;
            if (h != gLastSavedHash) {
                gLastSavedHash = h;
                LTSaveDataToPhotos(data);
                LPShowDebugBanner(@"Auto-saved photo", [UIColor colorWithRed:0.15 green:0.55 blue:0.25 alpha:0.95]);
            }
        } else {
            LPShowDebugBanner(@"Auto-save: photo data empty", nil);
        }
    }
}

static void (*orig_capturePhoto)(id, SEL, AVCapturePhotoSettings *, id) = NULL;
static void hook_capturePhoto(AVCapturePhotoOutput *self, SEL _cmd, AVCapturePhotoSettings *settings, id delegate) {
    if (delegate) {
        Class dc = object_getClass(delegate);
        NSString *clsName = NSStringFromClass(dc);
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            sSwizzledPhotoDelegates = [NSMutableSet set];
            sOrigDidFinishMap = [NSMutableDictionary dictionary];
        });
        SEL sel = @selector(captureOutput:didFinishProcessingPhoto:error:);
        BOOL hasSel = (class_getInstanceMethod(dc, sel) != NULL);
        if (LTPref(kPrefAutoSave, NO)) {
            LPShowDebugBanner([NSString stringWithFormat:@"AS cap: %@ m=%d", clsName ?: @"nil", hasSel ? 1 : 0],
                         [UIColor colorWithWhite:0.15 alpha:0.95]);
        }
        if (clsName && ![sSwizzledPhotoDelegates containsObject:clsName] && hasSel) {
            [sSwizzledPhotoDelegates addObject:clsName];
            IMP orig = NULL;
            if (LPSwizzleInstance(dc, sel, (IMP)hook_didFinishPhoto, &orig) && orig) {
                sOrigDidFinishMap[clsName] = [NSValue valueWithPointer:orig];
            }
        }
    }
    if (orig_capturePhoto) orig_capturePhoto(self, _cmd, settings, delegate);
}

static void LTSaveDataToPhotos(NSData *data) {
    if (!data.length) return;
    UIImage *img = [UIImage imageWithData:data];
    if (!img) return;

    void (^performSave)(void) = ^{
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            [PHAssetChangeRequest creationRequestForAssetFromImage:img];
        } completionHandler:^(BOOL success, NSError * _Nullable error) {
            if (!success && error) {
                LPShowBanner([NSString stringWithFormat:@"Auto-save failed: %@", error.localizedDescription], nil);
            }
        }];
    };

    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited) {
        performSave();
    } else if (status == PHAuthorizationStatusNotDetermined) {
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus newStatus) {
            if (newStatus == PHAuthorizationStatusAuthorized || newStatus == PHAuthorizationStatusLimited) {
                performSave();
            } else {
                LPShowBanner(@"Allow Photos access to use Auto-Save", nil);
            }
        }];
    } else {
        LPShowBanner(@"Photos access denied — enable in Settings", nil);
    }
}

static NSData *LTProcessPhotoData(NSData *data) {
    if (!data.length) return data;

    NSInteger qPct = [[NSUserDefaults standardUserDefaults] objectForKey:kPrefJpegQualityPct]
        ? LTIntPref(kPrefJpegQualityPct, 100) : 100;
    if (qPct >= 0 && qPct < 100) {
        CGFloat q = MAX(0.0, MIN(1.0, qPct / 100.0));
        UIImage *img = [UIImage imageWithData:data];
        if (img) {
            NSData *reenc = UIImageJPEGRepresentation(img, q);
            if (reenc.length) data = reenc;
        }
    }

    if (LTPref(kPrefAutoSave, NO)) {
        NSUInteger sampleLen = MIN(data.length, (NSUInteger)64);
        NSData *head = [data subdataWithRange:NSMakeRange(0, sampleLen)];
        NSUInteger h = head.hash ^ data.length;
        if (h != gLastSavedHash) {
            gLastSavedHash = h;
            LTSaveDataToPhotos(data);
        }
    }
    return data;
}

static IMP orig_fileDataRep = NULL;
static NSData *hook_fileDataRep(id self, SEL _cmd) {
    typedef NSData *(*Fn)(id, SEL);
    return LTProcessPhotoData(((Fn)orig_fileDataRep)(self, _cmd));
}

static IMP orig_fileDataRepCustom = NULL;
static NSData *hook_fileDataRepCustom(id self, SEL _cmd, id customizer) {
    typedef NSData *(*Fn)(id, SEL, id);
    return LTProcessPhotoData(((Fn)orig_fileDataRepCustom)(self, _cmd, customizer));
}

// ------------------------------------------------------------
// 5. Display, Popups, Contact Masking, Double-Tap Like, Unmute & Archive (LocketPlus)
// ------------------------------------------------------------
static NSString *LPMaskContactText(NSString *text) {
    if (text.length < 5) return text;
    NSRange at = [text rangeOfString:@"@"];
    if (at.location != NSNotFound && at.location > 0 && [text rangeOfString:@"." options:0 range:NSMakeRange(at.location, text.length - at.location)].location != NSNotFound) {
        NSString *first = [text substringToIndex:1];
        NSRange lastDot = [text rangeOfString:@"." options:NSBackwardsSearch];
        if (lastDot.location != NSNotFound && lastDot.location > at.location) {
            NSString *tld = [text substringFromIndex:lastDot.location];
            return [NSString stringWithFormat:@"%@***@***%@", first, tld];
        }
    }
    NSCharacterSet *nonDigits = [[NSCharacterSet decimalDigitCharacterSet] invertedSet];
    NSString *digits = [[text componentsSeparatedByCharactersInSet:nonDigits] componentsJoinedByString:@""];
    if (digits.length >= 8 && digits.length <= 15) {
        NSString *prefix = [text hasPrefix:@"+"] ? @"+" : @"";
        NSString *tail = [digits substringFromIndex:digits.length - 3];
        return [NSString stringWithFormat:@"%@*** *** %@", prefix, tail];
    }
    return text;
}

static UIImageView *LTFindLargestPhotoView(UIView *root) {
    if (!root) return nil;
    UIImageView *best = nil;
    CGFloat bestArea = 0;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    while (queue.count > 0) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05) continue;
        if ([v isKindOfClass:[UIImageView class]]) {
            UIImageView *iv = (UIImageView *)v;
            CGFloat w = iv.bounds.size.width;
            CGFloat h = iv.bounds.size.height;
            if (iv.image && w >= 120.0 && h >= 120.0) {
                CGFloat area = w * h;
                if (area > bestArea) {
                    bestArea = area;
                    best = iv;
                }
            }
        }
        [queue addObjectsFromArray:v.subviews];
    }
    return best;
}

static NSString *LTFindAuthorTextInView(UIView *root) {
    if (!root) return nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    while (queue.count > 0) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05) continue;
        if ([v isKindOfClass:[UILabel class]]) {
            NSString *t = [((UILabel *)v).text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (t.length >= 2 && t.length <= 40) return t;
        }
        [queue addObjectsFromArray:v.subviews];
    }
    return nil;
}

static NSString *LTContentIDForImage(UIImage *img) {
    if (!img) return nil;
    NSData *png = UIImageJPEGRepresentation(img, 0.25);
    if (!png.length) return nil;
    NSUInteger sample = MIN(png.length, (NSUInteger)256);
    NSData *slice = [png subdataWithRange:NSMakeRange(png.length / 2 - sample / 2, sample)];
    return [NSString stringWithFormat:@"img_%lu_%lu", (unsigned long)png.length, (unsigned long)slice.hash];
}

static BOOL LTObjectContainsHeart(id obj) {
    if (!obj) return NO;
    NSString *s = nil;
    if ([obj isKindOfClass:[NSString class]]) {
        s = (NSString *)obj;
    } else if ([obj isKindOfClass:[UILabel class]]) {
        s = ((UILabel *)obj).text;
    } else if ([obj isKindOfClass:[UIButton class]]) {
        s = [(UIButton *)obj titleForState:UIControlStateNormal];
    } else {
        s = [obj description];
    }
    if (!s.length) return NO;
    NSString *low = s.lowercaseString;
    return ([low containsString:@"heart"] || [low containsString:@"love"] ||
            [s containsString:@"\u2764"] || [s containsString:@"\u2665"] ||
            [s containsString:@"\U0001F495"] || [s containsString:@"\U0001F497"] ||
            [s containsString:@"\U0001F496"] || [s containsString:@"\U0001F9E1"] ||
            [s containsString:@"\U0001F49B"] || [s containsString:@"\U0001F49A"] ||
            [s containsString:@"\U0001F499"] || [s containsString:@"\U0001F49C"]);
}

static BOOL LTViewContainsHeartRecursively(UIView *v) {
    if (!v) return NO;
    if (LTObjectContainsHeart(v.accessibilityLabel)) return YES;
    if ([v isKindOfClass:[UILabel class]] && LTObjectContainsHeart(((UILabel *)v).text)) return YES;
    if ([v isKindOfClass:[UIButton class]] && LTObjectContainsHeart([(UIButton *)v titleForState:UIControlStateNormal])) return YES;
    id ec = LPIvarObject(v, "emojiContent");
    if (ec && LTObjectContainsHeart(ec)) return YES;
    for (UIView *sub in v.subviews) {
        if (LTViewContainsHeartRecursively(sub)) return YES;
    }
    return NO;
}

static BOOL LTFiredViewOrControlForce(UIView *v) {
    if (!v) return NO;
    if ([v isKindOfClass:[UIControl class]]) {
        [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchUpInside];
        return YES;
    }
    return LTFiredViewOrControl(v);
}

static NSString *LTTriggerHeartReactionWithDiag(UIView *cellRoot, BOOL *didFireOut) {
    if (didFireOut) *didFireOut = NO;
    UIWindow *win = LTActiveWindow();

    // 1. Find ReactionsQuickPickerView (prefer HistoryViewController.reactionQuickPickerView ivar)
    UIView *pickerView = nil;
    UIViewController *vc = LTOwningVC(cellRoot);
    while (vc) {
        id p = LPIvarObject(vc, "reactionQuickPickerView");
        if ([p isKindOfClass:[UIView class]]) { pickerView = (UIView *)p; break; }
        vc = vc.parentViewController;
    }
    if (!pickerView && win) {
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:win];
        while (q.count > 0) {
            UIView *cur = q.firstObject;
            [q removeObjectAtIndex:0];
            if ([NSStringFromClass([cur class]) containsString:@"ReactionsQuickPickerView"]) {
                pickerView = cur;
                break;
            }
            [q addObjectsFromArray:cur.subviews];
        }
    }

    // 2. Collect EmojiReactionButton candidates (prefer pickerView.reactionButtons ivar)
    NSMutableArray<UIView *> *candidates = [NSMutableArray array];
    if (pickerView) {
        id arrObj = LPIvarObject(pickerView, "reactionButtons");
        if ([arrObj isKindOfClass:[NSArray class]]) {
            for (id item in (NSArray *)arrObj) {
                if ([item isKindOfClass:[UIView class]]) [candidates addObject:(UIView *)item];
            }
        }
        // Also scan pickerView subviews for EmojiReactionButton
        if (candidates.count == 0) {
            NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:pickerView];
            while (q.count > 0) {
                UIView *cur = q.firstObject;
                [q removeObjectAtIndex:0];
                if ([NSStringFromClass([cur class]) containsString:@"EmojiReactionButton"]) {
                    [candidates addObject:cur];
                }
                [q addObjectsFromArray:cur.subviews];
            }
        }
    }
    // Window-wide fallback scan for EmojiReactionButton
    if (candidates.count == 0 && win) {
        NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:win];
        while (q.count > 0) {
            UIView *cur = q.firstObject;
            [q removeObjectAtIndex:0];
            if ([NSStringFromClass([cur class]) containsString:@"EmojiReactionButton"]) {
                [candidates addObject:cur];
            }
            [q addObjectsFromArray:cur.subviews];
        }
    }

    // 3. Pick exact heart button, else first button in reactionButtons
    UIView *heartBtn = nil;
    for (UIView *btn in candidates) {
        if (LTViewContainsHeartRecursively(btn)) {
            heartBtn = btn;
            break;
        }
    }
    if (!heartBtn && candidates.count > 0) {
        heartBtn = candidates.firstObject;
    }

    if (heartBtn) {
        BOOL fired = LTFiredViewOrControlForce(heartBtn);
        if (didFireOut) *didFireOut = fired;
        return [NSString stringWithFormat:@"DT: p=%@ n=%lu h=%@ cls=%@ fire=%@",
                pickerView ? @"Y" : @"N",
                (unsigned long)candidates.count,
                heartBtn ? @"Y" : @"N",
                NSStringFromClass([heartBtn class]),
                fired ? @"Y" : @"N"];
    }

    return [NSString stringWithFormat:@"DT: p=%@ n=%lu vis=%@",
            pickerView ? @"Y" : @"N",
            (unsigned long)candidates.count,
            (pickerView && !pickerView.hidden && pickerView.alpha > 0.05) ? @"Y" : @"N"];
}

static void LTSyncDoubleTapGesture(void);

@interface LPInteractionProxy : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)handleDoubleTapLike:(UITapGestureRecognizer *)gr;
@end

@implementation LPInteractionProxy
+ (instancetype)shared {
    static LPInteractionProxy *inst;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ inst = [[LPInteractionProxy alloc] init]; });
    return inst;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return YES;
}
- (UIView *)historyCellForView:(UIView *)v {
    UIView *cur = v;
    while (cur) {
        if ([cur isKindOfClass:[UICollectionViewCell class]]) {
            NSString *cls = NSStringFromClass([cur class]);
            if ([cls containsString:@"History"] || [cls containsString:@"Moment"] ||
                [cls containsString:@"Timeline"] || [cls containsString:@"Feed"]) {
                return cur;
            }
        }
        cur = cur.superview;
    }
    return nil;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldReceiveTouch:(UITouch *)touch {
    if (![LPConfig shared].enableDoubleTapLike) return NO;
    UIView *hit = touch.view;
    if (!hit) return NO;
    // Ignore all touches inside CameraViewController (never interfere with pinch-to-zoom or shutter)
    UIViewController *owner = LTOwningVC(hit);
    if (owner && [NSStringFromClass([owner class]) containsString:@"CameraViewController"]) {
        return NO;
    }
    // Ignore taps directly on small buttons, text inputs, or overlays
    UIView *cur = hit;
    while (cur) {
        if ([cur isKindOfClass:[UITextView class]] || [cur isKindOfClass:[UITextField class]] ||
            [cur isKindOfClass:[UIControl class]]) {
            return NO;
        }
        NSString *cls = NSStringFromClass([cur class]);
        if ([cls containsString:@"ReactionsQuickPickerView"] || [cls containsString:@"EmojiReactionButton"] ||
            [cls containsString:@"SettingsMenu"] || [cls containsString:@"CameraViewController"] ||
            [cls containsString:@"Retry"] || [cls containsString:@"Delete"] ||
            [cls containsString:@"Caption"] || [cls containsString:@"Overlay"] ||
            [cls containsString:@"Button"] || [cls containsString:@"ReplyBar"]) {
            return NO;
        }
        cur = cur.superview;
    }
    UIView *cellRoot = [self historyCellForView:hit];
    if (!cellRoot) return NO;
    // Restrict strictly to the cell's photo view hierarchy (never retryView, buttons, caption, or byline)
    id imgBox = LPIvarObject(cellRoot, "imageContainer") ?: LPIvarObject(cellRoot, "imageViewContainer") ?: LPIvarObject(cellRoot, "imageView");
    if ([imgBox isKindOfClass:[UIView class]]) {
        return (hit == imgBox || [hit isDescendantOfView:(UIView *)imgBox]);
    }
    return YES;
}
- (void)handleDoubleTapLike:(UITapGestureRecognizer *)gr {
    if (![LPConfig shared].enableDoubleTapLike || gr.state != UIGestureRecognizerStateRecognized) return;
    UIView *target = gr.view;
    CGPoint pt = [gr locationInView:target];

    UIView *hit = [target hitTest:pt withEvent:nil];
    UIView *cellRoot = [self historyCellForView:hit];
    if (!cellRoot) {
        LPShowDebugBanner([NSString stringWithFormat:@"DT skip: hit=%@", hit ? NSStringFromClass([hit class]) : @"nil"], nil);
        return;
    }

    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];

    BOOL sent = NO;
    NSString *diag = LTTriggerHeartReactionWithDiag(cellRoot, &sent);
    if (!sent) {
        LPShowDebugBanner(diag, nil);
    }

    UILabel *heart = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 88, 88)];
    heart.text = @"\U0001F49B";
    heart.font = [UIFont systemFontOfSize:70];
    heart.textAlignment = NSTextAlignmentCenter;
    heart.center = pt;
    heart.transform = CGAffineTransformMakeScale(0.3, 0.3);
    [target addSubview:heart];

    [UIView animateWithDuration:0.22 delay:0 usingSpringWithDamping:0.55 initialSpringVelocity:0.8 options:0 animations:^{
        heart.transform = CGAffineTransformMakeScale(1.15, 1.15);
    } completion:^(BOOL finished) {
        [UIView animateWithDuration:0.28 delay:0.15 options:UIViewAnimationOptionCurveEaseIn animations:^{
            heart.alpha = 0;
            heart.transform = CGAffineTransformMakeScale(1.5, 1.5);
        } completion:^(BOOL f) { [heart removeFromSuperview]; }];
    }];
}
@end

static void (*orig_setPreferredFPS)(id, SEL, NSInteger) = NULL;
static void hook_setPreferredFPS(id self, SEL _cmd, NSInteger fps) {
    if ([LPConfig shared].force120Hz && fps > 0 && fps < 120) fps = 120;
    if (orig_setPreferredFPS) orig_setPreferredFPS(self, _cmd, fps);
}

static void (*orig_setPreferredRange)(id, SEL, CAFrameRateRange) = NULL;
static void hook_setPreferredRange(id self, SEL _cmd, CAFrameRateRange range) {
    if ([LPConfig shared].force120Hz) {
        range = CAFrameRateRangeMake(80.0f, 120.0f, 120.0f);
    }
    if (orig_setPreferredRange) orig_setPreferredRange(self, _cmd, range);
}

static NSSet<NSString *> *sBlockedPopupClasses;
static NSSet<NSString *> *sBlockedPaywallClasses;
static NSSet<NSString *> *sBlockedTipViewClasses;
static NSSet<NSString *> *sMaskedProfileVCClasses;

static void (*orig_presentVC)(id, SEL, UIViewController *, BOOL, void (^)(void)) = NULL;
static void hook_presentVC(id self, SEL _cmd, UIViewController *vc, BOOL animated, void (^completion)(void)) {
    NSString *clsName = NSStringFromClass([vc class]);
    if ([LPConfig shared].hidePopupsAndTips && [sBlockedPopupClasses containsObject:clsName]) {
        if (completion) completion();
        return;
    }
    if ([LPConfig shared].hidePaywallPrompts && [sBlockedPaywallClasses containsObject:clsName]) {
        if (completion) completion();
        return;
    }
    if (orig_presentVC) orig_presentVC(self, _cmd, vc, animated, completion);
}

static void (*orig_viewDidMoveToWindow)(id, SEL) = NULL;
static void hook_viewDidMoveToWindow(UIView *self, SEL _cmd) {
    if (orig_viewDidMoveToWindow) orig_viewDidMoveToWindow(self, _cmd);
    if ([LPConfig shared].hidePopupsAndTips) {
        NSString *clsName = NSStringFromClass([self class]);
        if ([sBlockedTipViewClasses containsObject:clsName]) {
            self.hidden = YES;
            self.alpha = 0.0;
            self.userInteractionEnabled = NO;
        }
    }
}

static void (*orig_labelSetText)(id, SEL, NSString *) = NULL;
static void hook_labelSetText(UILabel *self, SEL _cmd, NSString *text) {
    if ([LPConfig shared].maskProfileContacts && text.length >= 5) {
        UIViewController *owner = LTOwningVC(self);
        if (owner && [sMaskedProfileVCClasses containsObject:NSStringFromClass([owner class])]) {
            text = LPMaskContactText(text);
        }
    }
    if (orig_labelSetText) orig_labelSetText(self, _cmd, text);
}

static void (*orig_playerSetMuted)(id, SEL, BOOL) = NULL;
static void hook_playerSetMuted(AVPlayer *self, SEL _cmd, BOOL muted) {
    if ([LPConfig shared].historyVideoUnmutedByDefault && muted) {
        UIViewController *top = LTTopVC(LTActiveWindow());
        NSString *tn = top ? NSStringFromClass([top class]) : @"";
        if ([tn containsString:@"History"] || [tn containsString:@"Home"]) {
            muted = NO;
        }
    }
    if (orig_playerSetMuted) orig_playerSetMuted(self, _cmd, muted);
}

static void (*orig_camViewDidAppear)(id, SEL, BOOL) = NULL;
static void hook_camViewDidAppear(UIViewController *self, SEL _cmd, BOOL animated) {
    if (orig_camViewDidAppear) orig_camViewDidAppear(self, _cmd, animated);
    sCameraVC = self;
    id sv = LPIvarObject(self, "sendControlsView");
    id cc = LPIvarObject(self, "capturedContainer");
    sCachedSendControlsView  = [sv isKindOfClass:[UIView class]] ? (UIView *)sv : nil;
    sCachedCapturedContainer = [cc isKindOfClass:[UIView class]] ? (UIView *)cc : nil;
    [[LPVolumeObserver shared] start];
    if (LTPref(kPrefBackCam, NO) && !gBackCamOneShotDone && sActiveSession) {
        LTAttemptInitialBackCamFlip(sActiveSession);
    }
}

static NSMutableSet<NSString *> *sArchivedInSession = nil;

static NSString *LTFindCaptionTextInView(UIView *root, NSString *excludeAuthor) {
    if (!root) return nil;
    NSString *best = nil;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    while (queue.count > 0) {
        UIView *v = queue.firstObject;
        [queue removeObjectAtIndex:0];
        if (v.hidden || v.alpha < 0.05) continue;
        if ([v isKindOfClass:[UILabel class]]) {
            NSString *t = [((UILabel *)v).text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (t.length >= 2 && t.length <= 140 && (!excludeAuthor || ![t isEqualToString:excludeAuthor])) {
                if (!best || t.length > best.length) best = t;
            }
        }
        [queue addObjectsFromArray:v.subviews];
    }
    return best;
}

static void LTArchiveCellSnapshot(UICollectionViewCell *cell, UIImageView *explicitIV) {
    if (!cell) return;
    UIImageView *iv = explicitIV ?: LPIvarObject(cell, "imageView");
    if (![iv isKindOfClass:[UIImageView class]] || !iv.image) {
        iv = LTFindLargestPhotoView(cell.contentView ?: cell);
    }
    if (!iv || !iv.image) return;
    if (iv.image.size.width < 120 || iv.image.size.height < 120) return;

    UILabel *nameLbl = LPIvarObject(cell, "nameLabel");
    NSString *rawAuthor = ([nameLbl isKindOfClass:[UILabel class]] && nameLbl.text.length)
        ? nameLbl.text
        : LTFindAuthorTextInView(cell.contentView ?: cell);
    NSString *author = [rawAuthor stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (author.length == 0) return; // wait until nameLabel/author text is populated so we don't bucket everything under "Friend"
    NSString *caption = LTFindCaptionTextInView(cell.contentView ?: cell, author);

    UIImage *snap = iv.image;
    NSString *explicitMid = LPIvarObject(cell, "md5") ?: LPIvarObject(cell, "id");
    if (![explicitMid isKindOfClass:[NSString class]]) explicitMid = nil;

    static dispatch_once_t setOnce;
    dispatch_once(&setOnce, ^{ sArchivedInSession = [NSMutableSet set]; });
    if (explicitMid.length > 0 && [sArchivedInSession containsObject:explicitMid]) return;

    static dispatch_queue_t sArchiveQueue;
    static dispatch_once_t aqOnce;
    dispatch_once(&aqOnce, ^{
        sArchiveQueue = dispatch_queue_create("com.3nderdev.lockettools.archive", DISPATCH_QUEUE_SERIAL);
    });
    dispatch_async(sArchiveQueue, ^{
        NSString *mid = explicitMid.length > 0 ? explicitMid : LTContentIDForImage(snap);
        if (mid.length == 0) return;
        @synchronized (sArchivedInSession) {
            if ([sArchivedInSession containsObject:mid]) return;
            [sArchivedInSession addObject:mid];
        }
        [LPArchive archiveSnapshotImage:snap caption:caption author:author momentID:mid];
    });
}

static void LPHandleHistoryCell(UICollectionViewCell *cell) {
    if (!cell) return;

    // 1. Double-tap is handled by a single window-level recognizer (never breaks on cell reuse).

    // 2. Upload failure notice banner
    if ([LPConfig shared].showUploadFailureBanner) {
        UIView *retryView = LPIvarObject(cell, "retryView");
        if ([retryView isKindOfClass:[UIView class]] && !retryView.hidden && retryView.alpha > 0.1 && retryView.window) {
            NSTimeInterval now = NSDate.date.timeIntervalSince1970;
            if (now - sLastFailureBannerTime > 6.0) {
                sLastFailureBannerTime = now;
                LPShowBanner(@"Moment upload failed — tap Retry on the card", nil);
            }
        }
    }

    // 3. Archive snapshot if image is already loaded
    LTArchiveCellSnapshot(cell, nil);
}

static void LTScanVisibleHistoryCells(void) {
    UIWindow *w = LTActiveWindow();
    if (!w) return;
    NSMutableArray<UIView *> *q = [NSMutableArray arrayWithObject:w];
    while (q.count > 0) {
        UIView *v = q.firstObject;
        [q removeObjectAtIndex:0];
        if ([v isKindOfClass:[UICollectionViewCell class]]) {
            NSString *cls = NSStringFromClass([v class]);
            if ([cls containsString:@"History"] || [cls containsString:@"Moment"] ||
                [cls containsString:@"Timeline"]) {
                LPHandleHistoryCell((UICollectionViewCell *)v);
            }
        }
        [q addObjectsFromArray:v.subviews];
    }
}

static void (*orig_ivSetImage)(id, SEL, UIImage *) = NULL;
static void hook_ivSetImage(UIImageView *self, SEL _cmd, UIImage *image) {
    if (orig_ivSetImage) orig_ivSetImage(self, _cmd, image);
    if (!image || image.size.width < 120 || image.size.height < 120) return;


    UIView *p = self.superview;
    int depth = 0;
    while (p && depth < 12) {
        if ([p isKindOfClass:[UICollectionViewCell class]]) {
            NSString *cls = NSStringFromClass([p class]);
            if ([cls containsString:@"History"] || [cls containsString:@"Moment"] ||
                [cls containsString:@"Timeline"]) {
                UICollectionViewCell *hc = (UICollectionViewCell *)p;
                __weak UICollectionViewCell *whc = hc;
                __weak UIImageView *wiv = self;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    if (whc && wiv) LTArchiveCellSnapshot(whc, wiv);
                });
            }
            break;
        }
        p = p.superview;
        depth++;
    }
}

static void (*orig_viewSetHidden)(id, SEL, BOOL) = NULL;
static NSTimeInterval gLastAutoSaveTime = 0;
static void LTTryAutoSaveFromCameraVC(void) {
    if (!LTPref(kPrefAutoSave, NO)) return;
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    if (now - gLastAutoSaveTime < 2.0) return;
    UIViewController *camVC = sCameraVC ?: LTFindCameraVC(LTActiveWindow().rootViewController);
    if (!camVC) return;
    UIImageView *origIV = LPIvarObject(camVC, "capturedOriginalImageView");
    UIImageView *capIV  = LPIvarObject(camVC, "capturedImageView");
    UIImage *img = ([origIV isKindOfClass:[UIImageView class]] && origIV.image) ? origIV.image :
                   ([capIV isKindOfClass:[UIImageView class]] && capIV.image) ? capIV.image : nil;
    if (!img || img.size.width < 120 || img.size.height < 120) return;
    NSInteger qPct = [[NSUserDefaults standardUserDefaults] objectForKey:kPrefJpegQualityPct]
        ? LTIntPref(kPrefJpegQualityPct, 100) : 100;
    CGFloat q = MAX(0.0, MIN(1.0, qPct / 100.0));
    NSData *jpg = UIImageJPEGRepresentation(img, q);
    if (!jpg.length) return;
    NSUInteger sampleLen = MIN(jpg.length, (NSUInteger)64);
    NSData *head = [jpg subdataWithRange:NSMakeRange(0, sampleLen)];
    NSUInteger h = head.hash ^ jpg.length;
    if (h != gLastSavedHash) {
        gLastSavedHash = h;
        gLastAutoSaveTime = now;
        LTSaveDataToPhotos(jpg);
    }
}
static void hook_viewSetHidden(UIView *self, SEL _cmd, BOOL hidden) {
    if (orig_viewSetHidden) orig_viewSetHidden(self, _cmd, hidden);
    if (!hidden && gPrefAutoSave && (self == sCachedSendControlsView || self == sCachedCapturedContainer)) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            LTTryAutoSaveFromCameraVC();
        });
    }
}

static void (*orig_histCellLayout)(id, SEL) = NULL;
static void hook_histCellLayout(UICollectionViewCell *self, SEL _cmd) {
    if (orig_histCellLayout) orig_histCellLayout(self, _cmd);
    LPHandleHistoryCell(self);
}

static void (*orig_collCellLayout)(id, SEL) = NULL;
static void hook_collCellLayout(UICollectionViewCell *self, SEL _cmd) {
    if (orig_collCellLayout) orig_collCellLayout(self, _cmd);
    static NSMutableDictionary<NSString *, NSNumber *> *sHistClsCache = nil;
    if (!sHistClsCache) sHistClsCache = [NSMutableDictionary dictionary];
    NSString *cls = NSStringFromClass([self class]);
    NSNumber *cached = sHistClsCache[cls];
    BOOL nameMatch = NO;
    if (cached) {
        nameMatch = cached.boolValue;
    } else {
        nameMatch = (![cls isEqualToString:@"_TtC7History33HistoryTimelineCollectionViewCell"] &&
                     ([cls containsString:@"History"] || [cls containsString:@"Moment"] ||
                      [cls containsString:@"Timeline"] || [cls containsString:@"Feed"] ||
                      [cls containsString:@"PhotoCell"]));
        sHistClsCache[cls] = @(nameMatch);
    }
    if (nameMatch) {
        LPHandleHistoryCell(self);
    }
}

// ------------------------------------------------------------
// 6. Brightness boost, Pocket lock, Privacy shield, App lock
// ------------------------------------------------------------
static CGFloat gSavedBrightness = -1.0;
static void LTSyncBrightness(BOOL active) {
    if (LTPref(kPrefFullBrightness, NO) && active) {
        if (gSavedBrightness < 0) gSavedBrightness = [UIScreen mainScreen].brightness;
        [UIScreen mainScreen].brightness = 1.0;
    } else if (gSavedBrightness >= 0) {
        [UIScreen mainScreen].brightness = gSavedBrightness;
        gSavedBrightness = -1.0;
    }
}

static UIView *gPocketOverlay = nil;
static BOOL gPocketLocked = NO;
static void (*orig_appSendEvent)(id, SEL, UIEvent *) = NULL;
static void hook_appSendEvent(id self, SEL _cmd, UIEvent *event) {
    if (gPocketLocked && event && event.type == UIEventTypeTouches) {
        return;
    }
    if (orig_appSendEvent) orig_appSendEvent(self, _cmd, event);
}
static void LTSyncPocketState(void) {
    BOOL enabled = LTPref(kPrefPocketLock, NO);
    UIDevice *dev = [UIDevice currentDevice];
    if (dev.isProximityMonitoringEnabled != enabled) {
        dev.proximityMonitoringEnabled = enabled;
    }
    BOOL covered = enabled && dev.proximityState;
    gPocketLocked = covered;
    if (covered) {
        UIWindow *w = LTActiveWindow();
        if (!w) return;
        if (!gPocketOverlay) {
            gPocketOverlay = [[UIView alloc] initWithFrame:w.bounds];
            gPocketOverlay.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.92];
            gPocketOverlay.userInteractionEnabled = YES;
            gPocketOverlay.exclusiveTouch = YES;
            gPocketOverlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            UILabel *lbl = [[UILabel alloc] init];
            lbl.text = @"Pocket Touch Lock Active";
            lbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.8];
            lbl.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
            [lbl sizeToFit];
            lbl.center = CGPointMake(CGRectGetMidX(gPocketOverlay.bounds), CGRectGetMidY(gPocketOverlay.bounds));
            lbl.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
            [gPocketOverlay addSubview:lbl];
        }
        gPocketOverlay.frame = w.bounds;
        if (gPocketOverlay.superview != w) [w addSubview:gPocketOverlay];
        [w bringSubviewToFront:gPocketOverlay];
    } else {
        [gPocketOverlay removeFromSuperview];
    }
}

static UIVisualEffectView *gPrivacyOverlay = nil;
static void LTShowPrivacyOverlay(BOOL show) {
    if (show && LTPref(kPrefPrivacyShield, NO)) {
        UIWindow *w = LTActiveWindow();
        if (!w) return;
        if (!gPrivacyOverlay) {
            UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialDark];
            gPrivacyOverlay = [[UIVisualEffectView alloc] initWithEffect:blur];
            gPrivacyOverlay.frame = w.bounds;
            gPrivacyOverlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        }
        gPrivacyOverlay.frame = w.bounds;
        if (gPrivacyOverlay.superview != w) [w addSubview:gPrivacyOverlay];
        [w bringSubviewToFront:gPrivacyOverlay];
    } else {
        [gPrivacyOverlay removeFromSuperview];
    }
}

static UIVisualEffectView *gLockOverlay = nil;
static BOOL gIsLocked = NO;
static void LTTriggerAuth(void);

@interface LTLockHelper : NSObject
+ (instancetype)shared;
- (void)unlockTapped;
@end
@implementation LTLockHelper
+ (instancetype)shared {
    static LTLockHelper *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [LTLockHelper new]; });
    return inst;
}
- (void)unlockTapped { LTTriggerAuth(); }
@end

static void LTShowLockOverlay(BOOL show) {
    UIWindow *w = LTActiveWindow();
    if (show && w) {
        gIsLocked = YES;
        if (!gLockOverlay) {
            UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
            gLockOverlay = [[UIVisualEffectView alloc] initWithEffect:blur];
            gLockOverlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
            [btn setTitle:@"Unlock Locket" forState:UIControlStateNormal];
            btn.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
            btn.frame = CGRectMake(0, 0, 180, 46);
            btn.center = CGPointMake(CGRectGetMidX(w.bounds), CGRectGetMidY(w.bounds));
            btn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
            [btn addTarget:[LTLockHelper shared] action:@selector(unlockTapped) forControlEvents:UIControlEventTouchUpInside];
            [gLockOverlay.contentView addSubview:btn];
        }
        gLockOverlay.frame = w.bounds;
        if (gLockOverlay.superview != w) [w addSubview:gLockOverlay];
        [w bringSubviewToFront:gLockOverlay];
    } else {
        gIsLocked = NO;
        [gLockOverlay removeFromSuperview];
    }
}

static void LTTriggerAuth(void) {
    if (!LTPref(kPrefAppLock, NO)) {
        LTShowLockOverlay(NO);
        return;
    }
    LAContext *ctx = [LAContext new];
    NSError *err = nil;
    if (![ctx canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:&err]) {
        LTShowLockOverlay(NO);
        return;
    }
    LTShowLockOverlay(YES);
    [ctx evaluatePolicy:LAPolicyDeviceOwnerAuthentication
        localizedReason:@"Unlock Locket"
                  reply:^(BOOL success, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (success) LTShowLockOverlay(NO);
        });
    }];
}

// ------------------------------------------------------------
// 7. Local Tools: Offline Caption Phrases & Friend Nicknames
// ------------------------------------------------------------
@interface LTCaptionsVC : UITableViewController
@property (nonatomic, strong) NSMutableArray<NSString *> *phrases;
@end

@implementation LTCaptionsVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Caption Phrases";
    NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:kPrefCaptionPhrases];
    self.phrases = saved ? [saved mutableCopy] : [NSMutableArray array];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(addPhrase)];
}
- (void)save { [[NSUserDefaults standardUserDefaults] setObject:self.phrases forKey:kPrefCaptionPhrases]; }
- (void)addPhrase {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"New Caption Phrase" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"Write phrase..."; }];
    [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *t = [ac.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (t.length) { [self.phrases addObject:t]; [self save]; [self.tableView reloadData]; }
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}
- (NSString *)batteryTimeStamp {
    [UIDevice currentDevice].batteryMonitoringEnabled = YES;
    float lvl = [UIDevice currentDevice].batteryLevel;
    NSString *batt = (lvl >= 0) ? [NSString stringWithFormat:@"%d%%", (int)round(lvl * 100)] : @"N/A";
    NSDateFormatter *df = [NSDateFormatter new];
    df.dateFormat = @"HH:mm";
    return [NSString stringWithFormat:@"%@ • %@", [df stringFromDate:[NSDate date]], batt];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 2; }
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return s == 0 ? @"Quick Stamp (tap to copy)" : @"Saved Phrases (tap to copy, swipe to delete)";
}
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return s == 0 ? 1 : self.phrases.count;
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    c.textLabel.text = ip.section == 0 ? [self batteryTimeStamp] : self.phrases[ip.row];
    return c;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    NSString *txt = ip.section == 0 ? [self batteryTimeStamp] : self.phrases[ip.row];
    [UIPasteboard generalPasteboard].string = txt;
    UIAlertController *ok = [UIAlertController alertControllerWithTitle:@"Copied" message:txt preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:ok animated:YES completion:^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.7 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [ok dismissViewControllerAnimated:YES completion:nil];
        });
    }];
}
- (BOOL)tableView:(UITableView *)tv canEditRowAtIndexPath:(NSIndexPath *)ip { return ip.section == 1; }
- (void)tableView:(UITableView *)tv commitEditingStyle:(UITableViewCellEditingStyle)st forRowAtIndexPath:(NSIndexPath *)ip {
    if (st == UITableViewCellEditingStyleDelete) {
        [self.phrases removeObjectAtIndex:ip.row];
        [self save];
        [tv deleteRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationAutomatic];
    }
}
@end

@interface LTFriendBookVC : UITableViewController
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *book;
@property (nonatomic, strong) NSArray<NSString *> *keys;
@end

@implementation LTFriendBookVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Friend Nicknames";
    NSDictionary *saved = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kPrefFriendBooks];
    self.book = saved ? [saved mutableCopy] : [NSMutableDictionary dictionary];
    NSDictionary *lpBook = [[LPConfig shared] friendNicknames];
    for (NSString *k in lpBook) {
        if (!self.book[k]) self.book[k] = lpBook[k];
    }
    [self refreshKeys];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(addEntry)];
}
- (void)refreshKeys {
    self.keys = [[self.book allKeys] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}
- (void)save { [[NSUserDefaults standardUserDefaults] setObject:self.book forKey:kPrefFriendBooks]; }
- (void)addEntry {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Add Nickname" message:@"Saved locally in LocketTools" preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"Username (e.g. @alex)"; }];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"Nickname"; }];
    [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [ac addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *u = [ac.textFields[0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *n = [ac.textFields[1].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (u.length && n.length) {
            self.book[u] = n;
            [[LPConfig shared] setNickname:n forFriend:u];
            [self save];
            [self refreshKeys];
            [self.tableView reloadData];
        }
    }]];
    [self presentViewController:ac animated:YES completion:nil];
}
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return self.keys.count; }
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    NSString *k = self.keys[ip.row];
    c.textLabel.text = k;
    c.detailTextLabel.text = self.book[k];
    return c;
}
- (void)tableView:(UITableView *)tv commitEditingStyle:(UITableViewCellEditingStyle)st forRowAtIndexPath:(NSIndexPath *)ip {
    if (st == UITableViewCellEditingStyleDelete) {
        [self.book removeObjectForKey:self.keys[ip.row]];
        [self save];
        [self refreshKeys];
        [tv deleteRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationAutomatic];
    }
}
@end

// ------------------------------------------------------------
// 8. Unified In-App Settings Sheet (3-finger long-press 0.5s)
// ------------------------------------------------------------
@interface LTSettingsVC : UITableViewController
@property (nonatomic, strong) NSArray<NSDictionary *> *sections;
@end

@implementation LTSettingsVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"LocketTools";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                             target:self
                             action:@selector(closeSelf)];
    self.sections = @[
        @{@"title": @"Camera & Capture", @"rows": @[
            @{@"type": @"toggle", @"title": @"Camera 3x3 Grid Overlay",       @"key": kPrefCamGrid,        @"def": @NO},
            @{@"type": @"toggle", @"title": @"Camera Level Line",             @"key": kPrefCamLevel,       @"def": @NO},
            @{@"type": @"toggle", @"title": @"Default to Back Camera",        @"key": kPrefBackCam,        @"def": @NO},
            @{@"type": @"toggle", @"title": @"Camera Torch Hold",             @"key": kPrefTorchHold,      @"def": @NO},
            @{@"type": @"toggle", @"title": @"Full Photo Fit (Aspect)",       @"key": kPrefFullPhotoFit,   @"def": @NO},
            @{@"type": @"toggle", @"title": @"Full-Screen Brightness",        @"key": kPrefFullBrightness, @"def": @NO},
            @{@"type": @"toggle", @"title": @"Pocket Touch Lock",             @"key": kPrefPocketLock,     @"def": @NO},
            @{@"type": @"toggle", @"title": @"Auto-Save Captured Photos",     @"key": kPrefAutoSave,       @"def": @NO},
            @{@"type": @"slider", @"title": @"JPEG Capture Quality",          @"key": kPrefJpegQualityPct},
            @{@"type": @"menu",   @"title": @"Volume Button Action",          @"key": @"LP_VolumeMode"},
        ]},
        @{@"title": @"Appearance & Quality of Life", @"rows": @[
            @{@"type": @"toggle", @"title": @"Keep Screen Awake",             @"key": kPrefKeepAwake,      @"def": @NO},
            @{@"type": @"toggle", @"title": @"Pure Black OLED Background",    @"key": kPrefPureBlackOLED,  @"def": @NO},
            @{@"type": @"menu",   @"title": @"Custom Accent Color",           @"key": kPrefAccentIdx},
            @{@"type": @"toggle", @"title": @"Mute Touch Haptics",            @"key": kPrefMuteHaptics,    @"def": @NO},
            @{@"type": @"toggle", @"title": @"Lock Portrait Orientation",     @"key": kPrefPortraitLock,   @"def": @NO},
            @{@"type": @"toggle", @"title": @"Hide Review Prompts",           @"key": kPrefHideReview,     @"def": @YES},
            @{@"type": @"toggle", @"title": @"Force 120 Hz / ProMotion",      @"key": @"LP_Force120Hz"},
            @{@"type": @"toggle", @"title": @"Hide Popups, Tips & Banners",   @"key": @"LP_HidePopups"},
            @{@"type": @"toggle", @"title": @"Hide Gold / Referral Prompts",  @"key": @"LP_HidePaywall"},
            @{@"type": @"toggle", @"title": @"Double-Tap Like in History",    @"key": @"LP_DoubleTapLike"},
            @{@"type": @"toggle", @"title": @"Unmute History Videos",         @"key": @"LP_UnmuteHistory"},
            @{@"type": @"toggle", @"title": @"Upload Failure Notice Banner",  @"key": @"LP_UploadBanner"},
            @{@"type": @"toggle", @"title": @"Show Debug Banners",            @"key": kPrefDebugBanners,   @"def": @NO},
        ]},
        @{@"title": @"Privacy & Security", @"rows": @[
            @{@"type": @"toggle", @"title": @"Block Ad & Analytics Hosts",    @"key": kPrefBlockAds,       @"def": @YES},
            @{@"type": @"toggle", @"title": @"Local App Lock (Face ID)",      @"key": kPrefAppLock,        @"def": @NO},
            @{@"type": @"toggle", @"title": @"App-Switcher Privacy Shield",   @"key": kPrefPrivacyShield,  @"def": @NO},
            @{@"type": @"toggle", @"title": @"Hide Notification Previews",    @"key": kPrefNotifPrivacy,   @"def": @NO},
            @{@"type": @"toggle", @"title": @"Mask Profile Contact Info",     @"key": @"LP_MaskContacts"},
            @{@"type": @"toggle", @"title": @"Ghost Mode (Block Read/View)",  @"key": @"LP_GhostMode"},
        ]},
        @{@"title": @"Local Tools", @"rows": @[
            @{@"type": @"push", @"title": @"Offline Caption Phrases",                      @"target": @"captions"},
            @{@"type": @"push", @"title": @"Friend Nicknames",                             @"target": @"friends"},
            @{@"type": @"push", @"title": @"Media Studio (Square / Trim / Still / Strip)", @"target": @"media"},
            @{@"type": @"push", @"title": @"History Hub (Search / Saved / Friends / ZIP)", @"target": @"history"},
        ]},
    ];
}
- (void)closeSelf { [self dismissViewControllerAnimated:YES completion:nil]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return self.sections.count; }
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s { return self.sections[s][@"title"]; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return [self.sections[s][@"rows"] count]; }
- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return UITableViewAutomaticDimension;
}
- (void)jpegSliderChanged:(UISlider *)sl {
    NSInteger pct = (NSInteger)lroundf(sl.value);
    LTSetIntPref(kPrefJpegQualityPct, pct);
    UILabel *valLbl = [sl.superview viewWithTag:9901];
    if (valLbl) valLbl.text = [NSString stringWithFormat:@"%ld%%", (long)pct];
}

- (BOOL)boolValueForItem:(NSDictionary *)item {
    NSString *key = item[@"key"];
    LPConfig *c = [LPConfig shared];
    if ([key isEqualToString:@"LP_Force120Hz"])    return c.force120Hz;
    if ([key isEqualToString:@"LP_HidePopups"])    return c.hidePopupsAndTips;
    if ([key isEqualToString:@"LP_HidePaywall"])   return c.hidePaywallPrompts;
    if ([key isEqualToString:@"LP_DoubleTapLike"]) return c.enableDoubleTapLike;
    if ([key isEqualToString:@"LP_UnmuteHistory"]) return c.historyVideoUnmutedByDefault;
    if ([key isEqualToString:@"LP_UploadBanner"])  return c.showUploadFailureBanner;
    if ([key isEqualToString:@"LP_MaskContacts"])  return c.maskProfileContacts;
    if ([key isEqualToString:@"LP_GhostMode"])     return c.ghostModeEnabled;
    return LTPref(key, [item[@"def"] boolValue]);
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSDictionary *item = self.sections[ip.section][@"rows"][ip.row];
    NSString *type = item[@"type"];
    if ([type isEqualToString:@"toggle"]) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.textLabel.text = item[@"title"];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        UISwitch *sw = [UISwitch new];
        sw.tag = ip.section * 100 + ip.row;
        sw.on = [self boolValueForItem:item];
        [sw addTarget:self action:@selector(toggled:) forControlEvents:UIControlEventValueChanged];
        c.accessoryView = sw;
        return c;
    } else if ([type isEqualToString:@"slider"]) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        NSInteger pct = [[NSUserDefaults standardUserDefaults] objectForKey:kPrefJpegQualityPct]
            ? LTIntPref(kPrefJpegQualityPct, 100) : 100;

        UILabel *lbl = [[UILabel alloc] init];
        lbl.translatesAutoresizingMaskIntoConstraints = NO;
        lbl.text = item[@"title"];
        lbl.font = [UIFont systemFontOfSize:16];

        UILabel *valLbl = [[UILabel alloc] init];
        valLbl.translatesAutoresizingMaskIntoConstraints = NO;
        valLbl.text = [NSString stringWithFormat:@"%ld%%", (long)pct];
        valLbl.font = [UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightRegular];
        valLbl.textColor = [UIColor secondaryLabelColor];
        valLbl.textAlignment = NSTextAlignmentRight;
        valLbl.tag = 9901;

        UISlider *sl = [[UISlider alloc] init];
        sl.translatesAutoresizingMaskIntoConstraints = NO;
        sl.minimumValue = 0;
        sl.maximumValue = 100;
        sl.value = pct;
        sl.continuous = YES;
        [sl addTarget:self action:@selector(jpegSliderChanged:) forControlEvents:UIControlEventValueChanged];

        [c.contentView addSubview:lbl];
        [c.contentView addSubview:valLbl];
        [c.contentView addSubview:sl];

        UILayoutGuide *m = c.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[
            [lbl.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [lbl.topAnchor constraintEqualToAnchor:c.contentView.topAnchor constant:10],
            [valLbl.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [valLbl.centerYAnchor constraintEqualToAnchor:lbl.centerYAnchor],
            [valLbl.leadingAnchor constraintGreaterThanOrEqualToAnchor:lbl.trailingAnchor constant:8],
            [sl.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [sl.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [sl.topAnchor constraintEqualToAnchor:lbl.bottomAnchor constant:6],
            [sl.bottomAnchor constraintEqualToAnchor:c.contentView.bottomAnchor constant:-10]
        ]];
        return c;
    } else if ([type isEqualToString:@"menu"]) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        c.textLabel.text = item[@"title"];
        NSString *key = item[@"key"];

        NSArray<NSString *> *names = [key isEqualToString:@"LP_VolumeMode"] ? LTVolumeModeNames() : LTAccentNames();
        NSInteger curIdx = [key isEqualToString:@"LP_VolumeMode"]
            ? MAX(0, MIN((NSInteger)names.count - 1, [LPConfig shared].volumeMode))
            : MAX(0, MIN((NSInteger)names.count - 1, LTIntPref(kPrefAccentIdx, 0)));

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        if (@available(iOS 15.0, *)) {
            UIButtonConfiguration *cfg = [UIButtonConfiguration plainButtonConfiguration];
            cfg.baseForegroundColor = [UIColor secondaryLabelColor];
            // changesSelectionAsPrimaryAction draws the native chevron.up.chevron.down indicator automatically
            cfg.contentInsets = NSDirectionalEdgeInsetsZero;
            cfg.title = names[curIdx];
            btn.configuration = cfg;
            btn.changesSelectionAsPrimaryAction = YES;
        } else {
            [btn setTitle:names[curIdx] forState:UIControlStateNormal];
            [btn setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
            UIImage *chev = [UIImage systemImageNamed:@"chevron.up.chevron.down"];
            [btn setImage:chev forState:UIControlStateNormal];
            btn.tintColor = [UIColor secondaryLabelColor];
            btn.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
        }

        if (@available(iOS 14.0, *)) {
            NSMutableArray<UIAction *> *actions = [NSMutableArray array];
            __weak typeof(self) ws = self;
            for (NSUInteger i = 0; i < names.count; i++) {
                NSInteger picked = (NSInteger)i;
                UIAction *act = [UIAction actionWithTitle:names[i] image:nil identifier:nil handler:^(UIAction * _Nonnull a) {
                    if ([key isEqualToString:@"LP_VolumeMode"]) {
                        LPConfig *cfg = [LPConfig shared];
                        cfg.volumeMode = (LPVolumeMode)picked;
                        if (cfg.volumeMode != LPVolumeModeOff) [[LPVolumeObserver shared] start];
                    } else {
                        LTSetIntPref(kPrefAccentIdx, picked);
                        LTApplyAllWindowAppearance();
                    }
                    [ws.tableView reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
                }];
                act.state = (picked == curIdx) ? UIMenuElementStateOn : UIMenuElementStateOff;
                [actions addObject:act];
            }
            btn.menu = [UIMenu menuWithTitle:@"" children:actions];
            btn.showsMenuAsPrimaryAction = YES;
        }
        [c.contentView addSubview:btn];
        UILayoutGuide *m = c.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[
            [btn.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [btn.centerYAnchor constraintEqualToAnchor:c.contentView.centerYAnchor]
        ]];
        return c;
    } else {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.textLabel.text = item[@"title"];
        c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return c;
    }
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    NSDictionary *item = self.sections[ip.section][@"rows"][ip.row];
    NSString *type = item[@"type"];
    if ([type isEqualToString:@"push"]) {
        NSString *target = item[@"target"];
        if ([target isEqualToString:@"captions"]) {
            [self.navigationController pushViewController:[[LTCaptionsVC alloc] initWithStyle:UITableViewStyleInsetGrouped] animated:YES];
        } else if ([target isEqualToString:@"friends"]) {
            [self.navigationController pushViewController:[[LTFriendBookVC alloc] initWithStyle:UITableViewStyleInsetGrouped] animated:YES];
        } else if ([target isEqualToString:@"media"]) {
            [LPMediaTools presentMediaStudioFromViewController:self];
        } else if ([target isEqualToString:@"history"]) {
            LTScanVisibleHistoryCells();
            [LPArchive presentHistoryHubFromViewController:self];
        }
    }
}

- (void)toggled:(UISwitch *)sw {
    NSInteger s = sw.tag / 100;
    NSInteger r = sw.tag % 100;
    NSDictionary *item = self.sections[s][@"rows"][r];
    NSString *key = item[@"key"];
    LPConfig *c = [LPConfig shared];

    if ([key isEqualToString:@"LP_Force120Hz"])         { c.force120Hz = sw.isOn; return; }
    if ([key isEqualToString:@"LP_HidePopups"])         { c.hidePopupsAndTips = sw.isOn; return; }
    if ([key isEqualToString:@"LP_HidePaywall"])        { c.hidePaywallPrompts = sw.isOn; return; }
    if ([key isEqualToString:@"LP_DoubleTapLike"])      { c.enableDoubleTapLike = sw.isOn; LTSyncDoubleTapGesture(); return; }
    if ([key isEqualToString:@"LP_UnmuteHistory"])      { c.historyVideoUnmutedByDefault = sw.isOn; return; }
    if ([key isEqualToString:@"LP_UploadBanner"])       { c.showUploadFailureBanner = sw.isOn; return; }
    if ([key isEqualToString:@"LP_MaskContacts"])       { c.maskProfileContacts = sw.isOn; return; }
    if ([key isEqualToString:@"LP_GhostMode"])          { c.ghostModeEnabled = sw.isOn; return; }

    LTSetPref(key, sw.isOn);
    LTSyncCachedPrefs();

    if ([key isEqualToString:kPrefKeepAwake]) {
        [UIApplication sharedApplication].idleTimerDisabled = sw.isOn;
    } else if ([key isEqualToString:kPrefCamLevel]) {
        [[LTLevelTracker shared] syncState];
        LTRefreshAllPreviewLayers();
    } else if ([key isEqualToString:kPrefCamGrid] || [key isEqualToString:kPrefFullPhotoFit]) {
        LTRefreshAllPreviewLayers();
    } else if ([key isEqualToString:kPrefTorchHold]) {
        LTApplyTorch(sw.isOn);
    } else if ([key isEqualToString:kPrefFullBrightness]) {
        LTSyncBrightness(YES);
    } else if ([key isEqualToString:kPrefPocketLock]) {
        LTSyncPocketState();
        if (sw.isOn) {
            UIDevice *dev = [UIDevice currentDevice];
            LPShowDebugBanner([NSString stringWithFormat:@"Pocket: prox=%@ state=%d",
                          dev.isProximityMonitoringEnabled ? @"ON" : @"OFF",
                          dev.proximityState ? 1 : 0],
                         [UIColor colorWithWhite:0.15 alpha:0.95]);
        }
    } else if ([key isEqualToString:kPrefPureBlackOLED]) {
        LTApplyAllWindowAppearance();
    } else if ([key isEqualToString:kPrefBackCam]) {
        gBackCamOneShotDone = NO;
        gBackCamRetryCount = 0;
        if (sw.isOn && sActiveSession) {
            LTAttemptInitialBackCamFlip(sActiveSession);
        }
    }
}
@end

// ------------------------------------------------------------
// 9. Gesture attachment (3-finger long-press 0.5s)
// ------------------------------------------------------------
@interface LTGestureTarget : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)openSettings:(UIGestureRecognizer *)gr;
@end

@implementation LTGestureTarget
+ (instancetype)shared {
    static LTGestureTarget *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [LTGestureTarget new]; });
    return inst;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return YES;
}
- (void)openSettings:(UIGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    if (gIsLocked) return;
    UIWindow *win = gr.view.window ?: ([gr.view isKindOfClass:[UIWindow class]] ? (UIWindow *)gr.view : nil);
    UIViewController *top = LTTopVC(win);
    if (!top) return;
    if ([top isKindOfClass:[UINavigationController class]]) {
        UINavigationController *nav = (UINavigationController *)top;
        if ([nav.topViewController isKindOfClass:[LTSettingsVC class]]) return;
    }
    UINavigationController *nav = [[UINavigationController alloc]
        initWithRootViewController:[[LTSettingsVC alloc] initWithStyle:UITableViewStyleInsetGrouped]];
    [top presentViewController:nav animated:YES completion:nil];
}
@end

static void LTAttachGesture(UIWindow *window) {
    if (!LTIsNormalAppWindow(window)) return;
    static const void *kKey = &kKey;
    if (objc_getAssociatedObject(window, kKey)) return;
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc]
        initWithTarget:[LTGestureTarget shared]
                action:@selector(openSettings:)];
    lp.numberOfTouchesRequired = 3;
    lp.minimumPressDuration = 0.5;
    lp.cancelsTouchesInView = NO;
    lp.delaysTouchesBegan = NO;
    lp.delaysTouchesEnded = NO;
    lp.delegate = [LTGestureTarget shared];
    [window addGestureRecognizer:lp];
    objc_setAssociatedObject(window, kKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void LTSyncDoubleTapGesture(void) {
    BOOL enabled = [LPConfig shared].enableDoubleTapLike;
    LPInteractionProxy *proxy = [LPInteractionProxy shared];
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if (![s isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) {
            BOOL normal = LTIsNormalAppWindow(w);
            NSMutableArray<UIGestureRecognizer *> *toRemove = nil;
            BOOL hasDT = NO;
            for (UIGestureRecognizer *gr in w.gestureRecognizers) {
                if (gr.delegate == proxy && [gr isKindOfClass:[UITapGestureRecognizer class]]) {
                    if (!enabled || !normal) {
                        if (!toRemove) toRemove = [NSMutableArray array];
                        [toRemove addObject:gr];
                    } else {
                        hasDT = YES;
                    }
                }
            }
            for (UIGestureRecognizer *gr in toRemove) {
                [w removeGestureRecognizer:gr];
            }
            if (enabled && normal && !hasDT) {
                UITapGestureRecognizer *dt = [[UITapGestureRecognizer alloc] initWithTarget:proxy action:@selector(handleDoubleTapLike:)];
                dt.numberOfTapsRequired = 2;
                dt.numberOfTouchesRequired = 1;
                dt.cancelsTouchesInView = NO;
                dt.delaysTouchesBegan = NO;
                dt.delaysTouchesEnded = NO;
                dt.delegate = proxy;
                [w addGestureRecognizer:dt];
            }
        }
    }
}

static void LTAttachAllWindows(void) {
    LTSyncDoubleTapGesture();
    for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in ((UIWindowScene *)s).windows) {
                LTAttachGesture(w);
                LTApplyWindowAppearance(w);
            }
        }
    }
}

// ------------------------------------------------------------
// 10. Constructor
// ------------------------------------------------------------
__attribute__((constructor))
static void LocketToolsInit(void) {
    sBlockedPopupClasses = [NSSet setWithArray:@[
        @"_TtC10AppFeature40BirthdaySharingPromptSheetViewController",
        @"_TtC10AppFeature40FeatureDiscoveryPopupSheetViewController",
        @"_TtC10AppFeature46RollcallHistoryFeaturePopupSheetViewController",
        @"_TtC6Camera33StreakRestorePromptViewController"
    ]];
    sBlockedPaywallClasses = [NSSet setWithArray:@[
        @"_TtC10AppFeature40LocketGoldPromoPromptSheetViewController",
        @"_TtC10AppFeature41RewardedReferralsPopupSheetViewController",
        @"_TtC10AppFeature40AmbassadorInvitePopupSheetViewController"
    ]];
    sBlockedTipViewClasses = [NSSet setWithArray:@[
        @"_TtC6Camera14CaptureToolTip",
        @"_TtC8Overlays25CaptionInteractionTipView",
        @"_TtC10AppFeature32FeatureDiscoveryPopupContentView"
    ]];
    sMaskedProfileVCClasses = [NSSet setWithArray:@[
        @"_TtC15SettingsFeature31SettingsMenuSheetViewController",
        @"_TtC15SettingsFeature30EditEmailAddressViewController",
        @"_TtC15SettingsFeature28UserDataExportViewController",
        @"_TtC14JournalFeature27ProfileMenuV2ViewController"
    ]];

    [LPConfig shared];

    // Network: telemetry/ad host blocker & Ghost Mode
    [NSURLProtocol registerClass:[LTBlockURLProtocol class]];
    Class cfg = objc_getClass("NSURLSessionConfiguration");
    if (cfg) {
        SwizzleClass(cfg, @selector(defaultSessionConfiguration), (IMP)hook_defaultCfg, &orig_defaultCfg);
        SwizzleClass(cfg, @selector(ephemeralSessionConfiguration), (IMP)hook_ephemeralCfg, &orig_ephemeralCfg);
    }
    LPSwizzleInstance(objc_getClass("NSURLSession"), @selector(dataTaskWithRequest:completionHandler:), (IMP)hook_dataTaskWithReq, (IMP *)&orig_dataTaskWithReq);

    // Review prompt suppression
    if (LTPref(kPrefHideReview, YES)) {
        Class sk = objc_getClass("SKStoreReviewController");
        if (sk) {
            SwizzleClass(sk, @selector(requestReview), (IMP)hook_noopReview, NULL);
            SwizzleClass(sk, @selector(requestReviewInScene:), (IMP)hook_noopReviewScene, NULL);
        }
    }

    // Haptics
    Class imp = objc_getClass("UIImpactFeedbackGenerator");
    if (imp) {
        LPSwizzleInstance(imp, @selector(impactOccurred), (IMP)hook_impact, &orig_impact);
        LPSwizzleInstance(imp, @selector(impactOccurredWithIntensity:), (IMP)hook_impactInt, &orig_impactInt);
    }
    LPSwizzleInstance(objc_getClass("UINotificationFeedbackGenerator"), @selector(notificationOccurred:), (IMP)hook_notifHaptic, &orig_notifHaptic);
    LPSwizzleInstance(objc_getClass("UISelectionFeedbackGenerator"), @selector(selectionChanged), (IMP)hook_selHaptic, &orig_selHaptic);

    // Orientation & Notification privacy
    LPSwizzleInstance(objc_getClass("UIView"), @selector(setBackgroundColor:), (IMP)hook_viewSetBgColor, (IMP *)&orig_viewSetBgColor);
    LPSwizzleInstance(objc_getClass("UIView"), @selector(setHidden:), (IMP)hook_viewSetHidden, (IMP *)&orig_viewSetHidden);
    LPSwizzleInstance(objc_getClass("UIApplication"), @selector(sendEvent:), (IMP)hook_appSendEvent, (IMP *)&orig_appSendEvent);
    LPSwizzleInstance(objc_getClass("UIViewController"), @selector(supportedInterfaceOrientations), (IMP)hook_orient, &orig_orient);
    dispatch_async(dispatch_get_main_queue(), ^{
        id appDel = [UIApplication sharedApplication].delegate;
        if (appDel) {
            static IMP orig_appOrient = NULL;
            SEL sel = @selector(application:supportedInterfaceOrientationsForWindow:);
            Class dc = object_getClass(appDel);
            if (![appDel respondsToSelector:sel]) {
                class_addMethod(dc, sel, imp_implementationWithBlock(^UIInterfaceOrientationMask(id _s, UIApplication *a, UIWindow *w) {
                    return LTPref(kPrefPortraitLock, NO) ? UIInterfaceOrientationMaskPortrait : UIInterfaceOrientationMaskAllButUpsideDown;
                }), "Q@:@@");
            } else {
                Method m = class_getInstanceMethod(dc, sel);
                if (m) {
                    orig_appOrient = method_getImplementation(m);
                    method_setImplementation(m, imp_implementationWithBlock(^UIInterfaceOrientationMask(id _s, UIApplication *a, UIWindow *w) {
                        if (LTPref(kPrefPortraitLock, NO)) return UIInterfaceOrientationMaskPortrait;
                        typedef UIInterfaceOrientationMask (*Fn)(id, SEL, UIApplication *, UIWindow *);
                        return ((Fn)orig_appOrient)(_s, sel, a, w);
                    }));
                }
            }
        }
    });
    LPSwizzleInstance(objc_getClass("UNMutableNotificationContent"), @selector(setBody:), (IMP)hook_setNotifBody, &orig_setNotifBody);

    // Camera hooks (LocketTools)
    LPSwizzleInstance(objc_getClass("AVCaptureConnection"), @selector(setVideoMirrored:), (IMP)hook_setVideoMirrored, (IMP *)&orig_setVideoMirrored);
    LPSwizzleInstance(objc_getClass("AVCaptureSession"), @selector(addInput:), (IMP)hook_addInput, &orig_addInput);
    LPSwizzleInstance(objc_getClass("AVCaptureSession"), @selector(startRunning), (IMP)hook_startRunning, &orig_startRunning);
    LPSwizzleInstance(objc_getClass("AVCaptureVideoPreviewLayer"), @selector(layoutSublayers), (IMP)hook_previewLayout, &orig_previewLayout);
    // Auto-Save now runs cleanly via sendControlsView / capturedContainer visibility

    // Display & QoL hooks (LocketPlus)
    LPSwizzleInstance(objc_getClass("CADisplayLink"), @selector(setPreferredFramesPerSecond:), (IMP)hook_setPreferredFPS, (IMP *)&orig_setPreferredFPS);
    if (@available(iOS 15.0, *)) {
        LPSwizzleInstance(objc_getClass("CADisplayLink"), @selector(setPreferredFrameRateRange:), (IMP)hook_setPreferredRange, (IMP *)&orig_setPreferredRange);
    }
    LPSwizzleInstance(objc_getClass("UIViewController"), @selector(presentViewController:animated:completion:), (IMP)hook_presentVC, (IMP *)&orig_presentVC);
    LPSwizzleInstance(objc_getClass("UIView"), @selector(didMoveToWindow), (IMP)hook_viewDidMoveToWindow, (IMP *)&orig_viewDidMoveToWindow);
    LPSwizzleInstance(objc_getClass("UILabel"), @selector(setText:), (IMP)hook_labelSetText, (IMP *)&orig_labelSetText);
    LPSwizzleInstance(objc_getClass("AVPlayer"), @selector(setMuted:), (IMP)hook_playerSetMuted, (IMP *)&orig_playerSetMuted);

    // Locket-specific class hooks + generic UICollectionViewCell fallback
    Class camCls = objc_getClass("_TtC6Camera20CameraViewController");
    if (camCls) {
        LPSwizzleInstance(camCls, @selector(viewDidAppear:), (IMP)hook_camViewDidAppear, (IMP *)&orig_camViewDidAppear);
    }
    Class histCls = objc_getClass("_TtC7History33HistoryTimelineCollectionViewCell");
    if (histCls) {
        LPSwizzleInstance(histCls, @selector(layoutSubviews), (IMP)hook_histCellLayout, (IMP *)&orig_histCellLayout);
    }
    LPSwizzleInstance(objc_getClass("UICollectionViewCell"), @selector(layoutSubviews), (IMP)hook_collCellLayout, (IMP *)&orig_collCellLayout);
    LPSwizzleInstance(objc_getClass("UIImageView"), @selector(setImage:), (IMP)hook_ivSetImage, (IMP *)&orig_ivSetImage);

    dispatch_async(dispatch_get_main_queue(), ^{
        if (LTPref(kPrefKeepAwake, NO)) {
            [UIApplication sharedApplication].idleTimerDisabled = YES;
        }
        LTSyncCachedPrefs();
        LTAttachAllWindows();
        LTSyncBrightness(YES);
        LTSyncPocketState();
        if (LTPref(kPrefAppLock, NO)) LTTriggerAuth();
        if ([LPConfig shared].volumeMode != LPVolumeModeOff) {
            [[LPVolumeObserver shared] start];
        }

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            LTAttachAllWindows();
            if ([LPConfig shared].volumeMode != LPVolumeModeOff) {
                [[LPVolumeObserver shared] start];
            }
        });

        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserverForName:UIDeviceProximityStateDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            LTSyncPocketState();
            if (LTPref(kPrefPocketLock, NO)) {
                LPShowDebugBanner([NSString stringWithFormat:@"Pocket notif: state=%d",
                              [UIDevice currentDevice].proximityState ? 1 : 0],
                             [UIColor colorWithWhite:0.15 alpha:0.95]);
            }
        }];
        [nc addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            LTSyncBrightness(NO);
            LTShowPrivacyOverlay(YES);
            LTLevelTracker *lt = [LTLevelTracker shared];
            if (lt.running) { [lt.mgr stopDeviceMotionUpdates]; lt.running = NO; }
        }];
        [nc addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            if (LTPref(kPrefAppLock, NO)) LTShowLockOverlay(YES);
        }];
        [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            LTAttachAllWindows();
            LTShowPrivacyOverlay(NO);
            LTSyncCachedPrefs();
            LTSyncBrightness(YES);
            LTSyncPocketState();
            [[LTLevelTracker shared] syncState];
            if ([LPConfig shared].volumeMode != LPVolumeModeOff) {
                [[LPVolumeObserver shared] start];
            }
            if (gIsLocked && LTPref(kPrefAppLock, NO)) LTTriggerAuth();
        }];
        [nc addObserverForName:UISceneDidActivateNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            LTAttachAllWindows();
        }];
    });
}
