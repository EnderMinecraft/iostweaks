#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface LPMediaTools : NSObject

/// Center-crops any video to a square MP4 (1:1) and optionally trims to [startSec, endSec].
+ (void)exportSquareVideoFromURL:(NSURL *)inputURL
                        startSec:(NSTimeInterval)startSec
                          endSec:(NSTimeInterval)endSec
                      completion:(void (^)(NSURL * _Nullable outputURL, NSError * _Nullable error))completion;

/// Extracts a high-resolution JPEG still frame from a video or motion photo video URL.
+ (void)extractStillFrameFromVideoURL:(NSURL *)videoURL
                               atTime:(NSTimeInterval)seconds
                           completion:(void (^)(UIImage * _Nullable image, NSError * _Nullable error))completion;

/// Generates a horizontal film-strip poster image from evenly spaced frames of a video.
+ (void)generateFilmStripPosterFromVideoURL:(NSURL *)videoURL
                                 frameCount:(NSInteger)frameCount
                                  tileWidth:(CGFloat)tileWidth
                                 completion:(void (^)(UIImage * _Nullable poster, NSError * _Nullable error))completion;

/// Saves an image or video URL to the Photos library (with user-friendly alert feedback).
+ (void)saveImageToPhotos:(UIImage *)image fromVC:(UIViewController *)vc;
+ (void)saveVideoToPhotos:(NSURL *)videoURL fromVC:(UIViewController *)vc;

/// Presents the built-in Media Studio action sheet (square import, trim, still, film-strip).
+ (void)presentMediaStudioFromViewController:(UIViewController *)vc;

@end

NS_ASSUME_NONNULL_END
