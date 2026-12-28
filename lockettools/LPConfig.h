#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, LPVolumeMode) {
    LPVolumeModeOff     = 0,
    LPVolumeModeCapture = 1,
    LPVolumeModeZoom    = 2
};

@interface LPConfig : NSObject

+ (instancetype)shared;

// Camera & Media
@property (nonatomic, assign) LPVolumeMode volumeMode;
@property (nonatomic, assign) float volumeZoomStep;

// Display & QoL
@property (nonatomic, assign) BOOL force120Hz;
@property (nonatomic, assign) BOOL hidePopupsAndTips;
@property (nonatomic, assign) BOOL hidePaywallPrompts;
@property (nonatomic, assign) BOOL enableDoubleTapLike;
@property (nonatomic, assign) BOOL historyVideoUnmutedByDefault;
@property (nonatomic, assign) BOOL showUploadFailureBanner;

// Privacy & Local Archive
@property (nonatomic, assign) BOOL maskProfileContacts;
@property (nonatomic, assign) BOOL ghostModeEnabled;
@property (nonatomic, copy) NSArray<NSString *> *ghostBlockedPathFragments;

// Local history/bookmarks store (Documents/LocketPlus/)
+ (NSString *)storageDirectory;
+ (NSString *)mediaArchiveDirectory;
- (NSArray<NSDictionary *> *)bookmarkedMoments;
- (void)addOrToggleBookmark:(NSDictionary *)moment;
- (void)recordSeenMoment:(NSDictionary *)moment;
- (NSArray<NSDictionary *> *)seenMoments;
- (NSDictionary<NSString *, NSString *> *)friendNicknames;
- (void)setNickname:(NSString *)nickname forFriend:(NSString *)friendName;

@end

NS_ASSUME_NONNULL_END
