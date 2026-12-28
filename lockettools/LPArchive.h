#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface LPArchive : NSObject

/// Saves a moment snapshot image into Documents/LocketPlus/Media/YYYY-MM/ for monthly export & anniversaries.
+ (void)archiveSnapshotImage:(UIImage *)image
                     caption:(nullable NSString *)caption
                      author:(nullable NSString *)author
                    momentID:(nullable NSString *)momentID;

/// Lists available YYYY-MM folders inside the local media archive.
+ (NSArray<NSString *> *)availableMonths;

/// Creates a zero-dependency STORE-method ZIP archive for the specified month (e.g. "2026-12").
+ (nullable NSURL *)createZipForMonth:(NSString *)yearMonth error:(NSError **)error;

/// Returns moments from seen/archived entries whose month-day matches today from a previous year (or recent favorites).
+ (NSArray<NSDictionary *> *)anniversaryMoments;

/// Presents the inline History Search, Bookmarks, Friend Cards, Monthly Zip Export, and Photo Reel viewer.
+ (void)presentHistoryHubFromViewController:(UIViewController *)vc;

@end

NS_ASSUME_NONNULL_END
