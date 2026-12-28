#import "LPMediaTools.h"
#import <AVFoundation/AVFoundation.h>
#import <Photos/Photos.h>
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

typedef NS_ENUM(NSInteger, LPMediaToolAction) {
    LPMediaToolActionSquareImport = 0,
    LPMediaToolActionTrim         = 1,
    LPMediaToolActionMotionStill  = 2,
    LPMediaToolActionFilmStrip    = 3
};

@interface LPMediaPickerBridge : NSObject <PHPickerViewControllerDelegate>
@property (nonatomic, weak) UIViewController *presenter;
@property (nonatomic, assign) LPMediaToolAction action;
@end

static LPMediaPickerBridge *sActiveBridge = nil;

@implementation LPMediaTools

+ (void)exportSquareVideoFromURL:(NSURL *)inputURL
                        startSec:(NSTimeInterval)startSec
                          endSec:(NSTimeInterval)endSec
                      completion:(void (^)(NSURL * _Nullable, NSError * _Nullable))completion {
    AVURLAsset *asset = [AVURLAsset assetWithURL:inputURL];
    AVAssetTrack *videoTrack = [asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
    if (!videoTrack) {
        NSError *err = [NSError errorWithDomain:@"LocketPlus" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"No video track found."}];
        if (completion) completion(nil, err);
        return;
    }

    CGSize natural = videoTrack.naturalSize;
    CGAffineTransform preferred = videoTrack.preferredTransform;
    CGRect transformed = CGRectApplyAffineTransform(CGRectMake(0, 0, natural.width, natural.height), preferred);
    CGFloat w = fabs(transformed.size.width);
    CGFloat h = fabs(transformed.size.height);
    CGFloat side = MIN(w, h);
    if (side <= 0) side = 720.0;

    AVMutableVideoComposition *comp = [AVMutableVideoComposition videoComposition];
    comp.renderSize = CGSizeMake(side, side);
    comp.frameDuration = CMTimeMake(1, 30);

    AVMutableVideoCompositionInstruction *instruction = [AVMutableVideoCompositionInstruction videoCompositionInstruction];
    CMTime duration = asset.duration;
    CMTime tStart = (startSec > 0) ? CMTimeMakeWithSeconds(startSec, 600) : kCMTimeZero;
    CMTime tEnd = (endSec > startSec && endSec <= CMTimeGetSeconds(duration)) ? CMTimeMakeWithSeconds(endSec, 600) : duration;
    instruction.timeRange = CMTimeRangeFromTimeToTime(tStart, tEnd);

    AVMutableVideoCompositionLayerInstruction *layerInst = [AVMutableVideoCompositionLayerInstruction videoCompositionLayerInstructionWithAssetTrack:videoTrack];
    // Shift origin to (0,0) then center-crop to square
    CGAffineTransform normalize = preferred;
    normalize.tx -= transformed.origin.x;
    normalize.ty -= transformed.origin.y;
    CGAffineTransform center = CGAffineTransformConcat(normalize, CGAffineTransformMakeTranslation(-(w - side) / 2.0, -(h - side) / 2.0));
    [layerInst setTransform:center atTime:kCMTimeZero];
    instruction.layerInstructions = @[layerInst];
    comp.instructions = @[instruction];

    NSString *outPath = [NSTemporaryDirectory() stringByAppendingPathComponent:
                         [NSString stringWithFormat:@"lp_square_%@.mp4", NSUUID.UUID.UUIDString]];
    NSURL *outURL = [NSURL fileURLWithPath:outPath];
    [[NSFileManager defaultManager] removeItemAtURL:outURL error:nil];

    AVAssetExportSession *exporter = [[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetHighestQuality];
    exporter.outputURL = outURL;
    exporter.outputFileType = AVFileTypeMPEG4;
    exporter.videoComposition = comp;
    exporter.timeRange = instruction.timeRange;
    exporter.shouldOptimizeForNetworkUse = YES;

    [exporter exportAsynchronouslyWithCompletionHandler:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            if (exporter.status == AVAssetExportSessionStatusCompleted) {
                if (completion) completion(outURL, nil);
            } else {
                if (completion) completion(nil, exporter.error);
            }
        });
    }];
}

+ (void)extractStillFrameFromVideoURL:(NSURL *)videoURL
                               atTime:(NSTimeInterval)seconds
                           completion:(void (^)(UIImage * _Nullable, NSError * _Nullable))completion {
    AVURLAsset *asset = [AVURLAsset assetWithURL:videoURL];
    AVAssetImageGenerator *gen = [[AVAssetImageGenerator alloc] initWithAsset:asset];
    gen.appliesPreferredTrackTransform = YES;
    gen.requestedTimeToleranceBefore = kCMTimeZero;
    gen.requestedTimeToleranceAfter = kCMTimeZero;

    CMTime time = CMTimeMakeWithSeconds(MAX(0, seconds), 600);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *err = nil;
        CGImageRef cgImg = [gen copyCGImageAtTime:time actualTime:NULL error:&err];
        UIImage *img = cgImg ? [UIImage imageWithCGImage:cgImg] : nil;
        if (cgImg) CGImageRelease(cgImg);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(img, err);
        });
    });
}

+ (void)generateFilmStripPosterFromVideoURL:(NSURL *)videoURL
                                 frameCount:(NSInteger)frameCount
                                  tileWidth:(CGFloat)tileWidth
                                 completion:(void (^)(UIImage * _Nullable, NSError * _Nullable))completion {
    if (frameCount < 2) frameCount = 6;
    if (tileWidth < 100) tileWidth = 360;

    AVURLAsset *asset = [AVURLAsset assetWithURL:videoURL];
    Float64 totalSec = CMTimeGetSeconds(asset.duration);
    if (totalSec <= 0.1 || isnan(totalSec)) {
        NSError *err = [NSError errorWithDomain:@"LocketPlus" code:-2 userInfo:@{NSLocalizedDescriptionKey: @"Invalid video duration."}];
        if (completion) completion(nil, err);
        return;
    }

    AVAssetImageGenerator *gen = [[AVAssetImageGenerator alloc] initWithAsset:asset];
    gen.appliesPreferredTrackTransform = YES;
    gen.maximumSize = CGSizeMake(tileWidth * 2, tileWidth * 2);

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableArray<UIImage *> *frames = [NSMutableArray array];
        for (NSInteger i = 0; i < frameCount; i++) {
            Float64 t = (totalSec * (i + 0.5)) / frameCount;
            CGImageRef cg = [gen copyCGImageAtTime:CMTimeMakeWithSeconds(t, 600) actualTime:NULL error:nil];
            if (cg) {
                [frames addObject:[UIImage imageWithCGImage:cg]];
                CGImageRelease(cg);
            }
        }
        if (frames.count == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil, [NSError errorWithDomain:@"LocketPlus" code:-3 userInfo:@{NSLocalizedDescriptionKey: @"Could not extract frames."}]);
            });
            return;
        }

        CGFloat border = 18.0;
        CGFloat gap = 10.0;
        CGFloat tileHeight = tileWidth;
        CGFloat totalW = border * 2 + frames.count * tileWidth + (frames.count - 1) * gap;
        CGFloat totalH = border * 2 + tileHeight + 28.0; // sprocket margin

        UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
        fmt.scale = 1.0;
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(totalW, totalH) format:fmt];
        UIImage *poster = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [[UIColor colorWithWhite:0.06 alpha:1.0] setFill];
            [ctx fillRect:CGRectMake(0, 0, totalW, totalH)];

            // Subtle film sprocket holes top & bottom
            [[UIColor colorWithWhite:0.22 alpha:1.0] setFill];
            for (CGFloat hx = border; hx < totalW - border; hx += 34.0) {
                UIBezierPath *topHole = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(hx, 8, 16, 10) cornerRadius:3];
                UIBezierPath *botHole = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(hx, totalH - 18, 16, 10) cornerRadius:3];
                [topHole fill];
                [botHole fill];
            }

            for (NSUInteger i = 0; i < frames.count; i++) {
                CGRect slot = CGRectMake(border + i * (tileWidth + gap), border + 14.0, tileWidth, tileHeight);
                UIBezierPath *clip = [UIBezierPath bezierPathWithRoundedRect:slot cornerRadius:12];
                CGContextSaveGState(ctx.CGContext);
                [clip addClip];
                UIImage *img = frames[i];
                CGFloat scale = MAX(slot.size.width / img.size.width, slot.size.height / img.size.height);
                CGSize drawSize = CGSizeMake(img.size.width * scale, img.size.height * scale);
                CGRect drawRect = CGRectMake(slot.origin.x + (slot.size.width - drawSize.width) / 2.0,
                                             slot.origin.y + (slot.size.height - drawSize.height) / 2.0,
                                             drawSize.width, drawSize.height);
                [img drawInRect:drawRect];
                CGContextRestoreGState(ctx.CGContext);
            }
        }];

        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(poster, nil);
        });
    });
}

+ (void)saveImageToPhotos:(UIImage *)image fromVC:(UIViewController *)vc {
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
        if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self showAlert:@"Photos Access Needed" message:@"Enable Add Photos permission in Settings to save media." fromVC:vc];
            });
            return;
        }
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            [PHAssetChangeRequest creationRequestForAssetFromImage:image];
        } completionHandler:^(BOOL success, NSError * _Nullable error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self showAlert:success ? @"Saved" : @"Save Failed"
                        message:success ? @"Image saved to your Photos library." : (error.localizedDescription ?: @"Unknown error")
                         fromVC:vc];
            });
        }];
    }];
}

+ (void)saveVideoToPhotos:(NSURL *)videoURL fromVC:(UIViewController *)vc {
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
        if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self showAlert:@"Photos Access Needed" message:@"Enable Add Photos permission in Settings to save media." fromVC:vc];
            });
            return;
        }
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:videoURL];
        } completionHandler:^(BOOL success, NSError * _Nullable error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self showAlert:success ? @"Saved" : @"Save Failed"
                        message:success ? @"Video saved to your Photos library." : (error.localizedDescription ?: @"Unknown error")
                         fromVC:vc];
            });
        }];
    }];
}

+ (void)showAlert:(NSString *)title message:(NSString *)message fromVC:(UIViewController *)vc {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}

+ (void)presentMediaStudioFromViewController:(UIViewController *)vc {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"LocketPlus Media Studio"
                                                                   message:@"Choose a local video/photo utility"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    void (^launchPicker)(LPMediaToolAction) = ^(LPMediaToolAction action) {
        LPMediaPickerBridge *bridge = [[LPMediaPickerBridge alloc] init];
        bridge.presenter = vc;
        bridge.action = action;
        sActiveBridge = bridge;

        PHPickerConfiguration *cfg = [[PHPickerConfiguration alloc] init];
        cfg.selectionLimit = 1;
        cfg.filter = (action == LPMediaToolActionMotionStill)
            ? [PHPickerFilter anyFilterMatchingSubfilters:@[[PHPickerFilter videosFilter], [PHPickerFilter livePhotosFilter]]]
            : [PHPickerFilter videosFilter];
        PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:cfg];
        picker.delegate = bridge;
        [vc presentViewController:picker animated:YES completion:nil];
    };

    [sheet addAction:[UIAlertAction actionWithTitle:@"Square Video Import (1:1 MP4)" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull a) {
        launchPicker(LPMediaToolActionSquareImport);
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Trim & Export Square Video" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull a) {
        launchPicker(LPMediaToolActionTrim);
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Extract Motion Photo Still" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull a) {
        launchPicker(LPMediaToolActionMotionStill);
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Generate Film-Strip Poster" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull a) {
        launchPicker(LPMediaToolActionFilmStrip);
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [vc presentViewController:sheet animated:YES completion:nil];
}

@end

@implementation LPMediaPickerBridge

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:^{
        PHPickerResult *first = results.firstObject;
        if (!first || !self.presenter) {
            sActiveBridge = nil;
            return;
        }
        NSItemProvider *provider = first.itemProvider;
        NSString *movieType = UTTypeMovie.identifier;
        if (![provider hasItemConformingToTypeIdentifier:movieType]) {
            [LPMediaTools showAlert:@"Unsupported Item" message:@"Please pick a video or Live Photo with video data." fromVC:self.presenter];
            sActiveBridge = nil;
            return;
        }

        [provider loadFileRepresentationForTypeIdentifier:movieType completionHandler:^(NSURL * _Nullable url, NSError * _Nullable error) {
            if (!url) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [LPMediaTools showAlert:@"Load Failed" message:error.localizedDescription ?: @"Could not load video." fromVC:self.presenter];
                    sActiveBridge = nil;
                });
                return;
            }
            NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:
                                 [NSString stringWithFormat:@"lp_src_%@.mov", NSUUID.UUID.UUIDString]];
            NSURL *localCopy = [NSURL fileURLWithPath:tmpPath];
            [[NSFileManager defaultManager] copyItemAtURL:url toURL:localCopy error:nil];

            dispatch_async(dispatch_get_main_queue(), ^{
                UIViewController *vc = self.presenter;
                if (self.action == LPMediaToolActionSquareImport) {
                    [LPMediaTools exportSquareVideoFromURL:localCopy startSec:0 endSec:0 completion:^(NSURL *outURL, NSError *err) {
                        if (outURL) [LPMediaTools saveVideoToPhotos:outURL fromVC:vc];
                        else [LPMediaTools showAlert:@"Export Failed" message:err.localizedDescription ?: @"Error" fromVC:vc];
                        sActiveBridge = nil;
                    }];
                } else if (self.action == LPMediaToolActionTrim) {
                    AVURLAsset *asset = [AVURLAsset assetWithURL:localCopy];
                    double dur = CMTimeGetSeconds(asset.duration);
                    UIAlertController *prompt = [UIAlertController alertControllerWithTitle:@"Trim Video (seconds)"
                                                                                    message:[NSString stringWithFormat:@"Duration: %.1fs", dur]
                                                                             preferredStyle:UIAlertControllerStyleAlert];
                    [prompt addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"Start (e.g. 0.0)"; tf.text = @"0"; tf.keyboardType = UIKeyboardTypeDecimalPad; }];
                    [prompt addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"End (e.g. 5.0)"; tf.text = [NSString stringWithFormat:@"%.1f", MIN(dur, 10.0)]; tf.keyboardType = UIKeyboardTypeDecimalPad; }];
                    [prompt addAction:[UIAlertAction actionWithTitle:@"Export" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull a) {
                        double s = [prompt.textFields[0].text doubleValue];
                        double e = [prompt.textFields[1].text doubleValue];
                        [LPMediaTools exportSquareVideoFromURL:localCopy startSec:s endSec:e completion:^(NSURL *outURL, NSError *err) {
                            if (outURL) [LPMediaTools saveVideoToPhotos:outURL fromVC:vc];
                            else [LPMediaTools showAlert:@"Trim Failed" message:err.localizedDescription ?: @"Error" fromVC:vc];
                            sActiveBridge = nil;
                        }];
                    }]];
                    [prompt addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull a) { sActiveBridge = nil; }]];
                    [vc presentViewController:prompt animated:YES completion:nil];
                } else if (self.action == LPMediaToolActionMotionStill) {
                    [LPMediaTools extractStillFrameFromVideoURL:localCopy atTime:0.5 completion:^(UIImage *img, NSError *err) {
                        if (img) [LPMediaTools saveImageToPhotos:img fromVC:vc];
                        else [LPMediaTools showAlert:@"Still Failed" message:err.localizedDescription ?: @"Error" fromVC:vc];
                        sActiveBridge = nil;
                    }];
                } else if (self.action == LPMediaToolActionFilmStrip) {
                    [LPMediaTools generateFilmStripPosterFromVideoURL:localCopy frameCount:6 tileWidth:360 completion:^(UIImage *poster, NSError *err) {
                        if (poster) [LPMediaTools saveImageToPhotos:poster fromVC:vc];
                        else [LPMediaTools showAlert:@"Poster Failed" message:err.localizedDescription ?: @"Error" fromVC:vc];
                        sActiveBridge = nil;
                    }];
                }
            });
        }];
    }];
}

@end
