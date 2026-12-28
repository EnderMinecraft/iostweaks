#import "LPConfig.h"

static NSString * const kLPVolumeModeKey        = @"lp.volumeMode";
static NSString * const kLPVolumeZoomStepKey    = @"lp.volumeZoomStep";
static NSString * const kLPForce120HzKey        = @"lp.force120Hz";
static NSString * const kLPHidePopupsKey        = @"lp.hidePopupsAndTips";
static NSString * const kLPHidePaywallsKey      = @"lp.hidePaywallPrompts";
static NSString * const kLPDoubleTapLikeKey     = @"lp.doubleTapLike";
static NSString * const kLPHistoryUnmutedKey    = @"lp.historyVideoUnmuted";
static NSString * const kLPUploadBannerKey      = @"lp.uploadFailureBanner";
static NSString * const kLPMaskContactsKey      = @"lp.maskProfileContacts";
static NSString * const kLPGhostModeKey         = @"lp.ghostMode";
static NSString * const kLPGhostPathsKey        = @"lp.ghostBlockedPaths";

static NSString * const kLPBookmarksFile        = @"bookmarks.json";
static NSString * const kLPSeenMomentsFile      = @"seen_moments.json";
static NSString * const kLPFriendNicknamesFile  = @"friend_book.json";

@implementation LPConfig

+ (instancetype)shared {
    static LPConfig *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LPConfig alloc] init];
        [instance registerDefaults];
    });
    return instance;
}

- (void)registerDefaults {
    [[NSUserDefaults standardUserDefaults] registerDefaults:@{
        kLPVolumeModeKey: @(LPVolumeModeCapture),
        kLPVolumeZoomStepKey: @(0.35f),
        kLPForce120HzKey: @(YES),
        kLPHidePopupsKey: @(YES),
        kLPHidePaywallsKey: @(NO),
        kLPDoubleTapLikeKey: @(YES),
        kLPHistoryUnmutedKey: @(NO),
        kLPUploadBannerKey: @(YES),
        kLPMaskContactsKey: @(NO),
        kLPGhostModeKey: @(NO),
        kLPGhostPathsKey: @[
            @"markAsRead",
            @"markMomentViewed",
            @"readReceipt",
            @"markViewed",
            @"view_moment"
        ]
    }];
}

#pragma mark - Settings Properties

- (LPVolumeMode)volumeMode {
    return [[NSUserDefaults standardUserDefaults] integerForKey:kLPVolumeModeKey];
}
- (void)setVolumeMode:(LPVolumeMode)volumeMode {
    [[NSUserDefaults standardUserDefaults] setInteger:volumeMode forKey:kLPVolumeModeKey];
}

- (float)volumeZoomStep {
    float v = [[NSUserDefaults standardUserDefaults] floatForKey:kLPVolumeZoomStepKey];
    return v > 0.05f ? v : 0.35f;
}
- (void)setVolumeZoomStep:(float)volumeZoomStep {
    [[NSUserDefaults standardUserDefaults] setFloat:volumeZoomStep forKey:kLPVolumeZoomStepKey];
}

- (BOOL)force120Hz {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kLPForce120HzKey];
}
- (void)setForce120Hz:(BOOL)force120Hz {
    [[NSUserDefaults standardUserDefaults] setBool:force120Hz forKey:kLPForce120HzKey];
}

- (BOOL)hidePopupsAndTips {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kLPHidePopupsKey];
}
- (void)setHidePopupsAndTips:(BOOL)hidePopupsAndTips {
    [[NSUserDefaults standardUserDefaults] setBool:hidePopupsAndTips forKey:kLPHidePopupsKey];
}

- (BOOL)hidePaywallPrompts {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kLPHidePaywallsKey];
}
- (void)setHidePaywallPrompts:(BOOL)hidePaywallPrompts {
    [[NSUserDefaults standardUserDefaults] setBool:hidePaywallPrompts forKey:kLPHidePaywallsKey];
}

- (BOOL)enableDoubleTapLike {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kLPDoubleTapLikeKey];
}
- (void)setEnableDoubleTapLike:(BOOL)enableDoubleTapLike {
    [[NSUserDefaults standardUserDefaults] setBool:enableDoubleTapLike forKey:kLPDoubleTapLikeKey];
}

- (BOOL)historyVideoUnmutedByDefault {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kLPHistoryUnmutedKey];
}
- (void)setHistoryVideoUnmutedByDefault:(BOOL)historyVideoUnmutedByDefault {
    [[NSUserDefaults standardUserDefaults] setBool:historyVideoUnmutedByDefault forKey:kLPHistoryUnmutedKey];
}

- (BOOL)showUploadFailureBanner {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kLPUploadBannerKey];
}
- (void)setShowUploadFailureBanner:(BOOL)showUploadFailureBanner {
    [[NSUserDefaults standardUserDefaults] setBool:showUploadFailureBanner forKey:kLPUploadBannerKey];
}

- (BOOL)maskProfileContacts {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kLPMaskContactsKey];
}
- (void)setMaskProfileContacts:(BOOL)maskProfileContacts {
    [[NSUserDefaults standardUserDefaults] setBool:maskProfileContacts forKey:kLPMaskContactsKey];
}

- (BOOL)ghostModeEnabled {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kLPGhostModeKey];
}
- (void)setGhostModeEnabled:(BOOL)ghostModeEnabled {
    [[NSUserDefaults standardUserDefaults] setBool:ghostModeEnabled forKey:kLPGhostModeKey];
}

- (NSArray<NSString *> *)ghostBlockedPathFragments {
    NSArray *arr = [[NSUserDefaults standardUserDefaults] arrayForKey:kLPGhostPathsKey];
    return arr ?: @[];
}
- (void)setGhostBlockedPathFragments:(NSArray<NSString *> *)ghostBlockedPathFragments {
    [[NSUserDefaults standardUserDefaults] setObject:ghostBlockedPathFragments forKey:kLPGhostPathsKey];
}

#pragma mark - Storage Helpers

+ (NSString *)storageDirectory {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *dir = [docs stringByAppendingPathComponent:@"LocketPlus"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

+ (NSString *)mediaArchiveDirectory {
    NSString *dir = [[self storageDirectory] stringByAppendingPathComponent:@"Media"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

- (id)readJSON:(NSString *)filename fallback:(id)fallback {
    NSString *path = [[LPConfig storageDirectory] stringByAppendingPathComponent:filename];
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return fallback;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return obj ?: fallback;
}

- (void)writeJSON:(id)obj filename:(NSString *)filename {
    NSString *path = [[LPConfig storageDirectory] stringByAppendingPathComponent:filename];
    NSData *data = [NSJSONSerialization dataWithJSONObject:obj options:NSJSONWritingPrettyPrinted error:nil];
    if (data) [data writeToFile:path atomically:YES];
}

- (NSArray<NSDictionary *> *)bookmarkedMoments {
    return [self readJSON:kLPBookmarksFile fallback:@[]];
}

- (void)addOrToggleBookmark:(NSDictionary *)moment {
    NSMutableArray *items = [[self bookmarkedMoments] mutableCopy];
    NSString *mid = moment[@"id"] ?: @"";
    if (mid.length == 0) return;

    NSInteger found = NSNotFound;
    for (NSUInteger i = 0; i < items.count; i++) {
        if ([items[i][@"id"] isEqualToString:mid]) {
            found = i;
            break;
        }
    }
    if (found != NSNotFound) {
        [items removeObjectAtIndex:found];
    } else {
        [items insertObject:moment atIndex:0];
    }
    [self writeJSON:items filename:kLPBookmarksFile];
}

- (NSArray<NSDictionary *> *)seenMoments {
    return [self readJSON:kLPSeenMomentsFile fallback:@[]];
}

- (void)recordSeenMoment:(NSDictionary *)moment {
    NSString *mid = moment[@"id"] ?: @"";
    if (mid.length == 0) return;
    NSMutableArray *items = [[self seenMoments] mutableCopy];
    for (NSDictionary *existing in items) {
        if ([existing[@"id"] isEqualToString:mid]) return;
    }
    [items insertObject:moment atIndex:0];
    if (items.count > 1000) {
        [items removeObjectsInRange:NSMakeRange(1000, items.count - 1000)];
    }
    [self writeJSON:items filename:kLPSeenMomentsFile];
}

- (NSDictionary<NSString *, NSString *> *)friendNicknames {
    return [self readJSON:kLPFriendNicknamesFile fallback:@{}];
}

- (void)setNickname:(NSString *)nickname forFriend:(NSString *)friendName {
    if (friendName.length == 0) return;
    NSMutableDictionary *dict = [[self friendNicknames] mutableCopy];
    if (nickname.length == 0) {
        [dict removeObjectForKey:friendName];
    } else {
        dict[friendName] = nickname;
    }
    [self writeJSON:dict filename:kLPFriendNicknamesFile];
}

@end
