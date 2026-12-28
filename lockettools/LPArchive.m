#import "LPArchive.h"
#import "LPConfig.h"
#import <zlib.h>

#pragma mark - Minimal Zero-Dependency ZIP Writer (STORE method + CRC32)

static void lp_appendU16(NSMutableData *d, uint16_t v) { [d appendBytes:&v length:2]; }
static void lp_appendU32(NSMutableData *d, uint32_t v) { [d appendBytes:&v length:4]; }

static NSData *lp_buildZipFromFiles(NSArray<NSString *> *filePaths) {
    NSMutableData *zip = [NSMutableData data];
    NSMutableData *central = [NSMutableData data];
    uint16_t entryCount = 0;

    for (NSString *path in filePaths) {
        NSData *content = [NSData dataWithContentsOfFile:path];
        if (!content) continue;
        NSString *name = path.lastPathComponent;
        NSData *nameData = [name dataUsingEncoding:NSUTF8StringEncoding];
        uint32_t offset = (uint32_t)zip.length;
        uint32_t crc = (uint32_t)crc32(0L, content.bytes, (uInt)content.length);
        uint32_t size = (uint32_t)content.length;

        // Local file header
        lp_appendU32(zip, 0x04034b50);
        lp_appendU16(zip, 20);      // version needed
        lp_appendU16(zip, 0);       // flags
        lp_appendU16(zip, 0);       // method: STORE
        lp_appendU16(zip, 0);       // mod time
        lp_appendU16(zip, 0);       // mod date
        lp_appendU32(zip, crc);
        lp_appendU32(zip, size);
        lp_appendU32(zip, size);
        lp_appendU16(zip, (uint16_t)nameData.length);
        lp_appendU16(zip, 0);
        [zip appendData:nameData];
        [zip appendData:content];

        // Central directory header
        lp_appendU32(central, 0x02014b50);
        lp_appendU16(central, 20);
        lp_appendU16(central, 20);
        lp_appendU16(central, 0);
        lp_appendU16(central, 0);
        lp_appendU16(central, 0);
        lp_appendU16(central, 0);
        lp_appendU32(central, crc);
        lp_appendU32(central, size);
        lp_appendU32(central, size);
        lp_appendU16(central, (uint16_t)nameData.length);
        lp_appendU16(central, 0);
        lp_appendU16(central, 0);
        lp_appendU16(central, 0);
        lp_appendU16(central, 0);
        lp_appendU32(central, 0);
        lp_appendU32(central, offset);
        [central appendData:nameData];
        entryCount++;
    }

    uint32_t cdOffset = (uint32_t)zip.length;
    [zip appendData:central];
    uint32_t cdSize = (uint32_t)central.length;

    // End of central directory
    lp_appendU32(zip, 0x06054b50);
    lp_appendU16(zip, 0);
    lp_appendU16(zip, 0);
    lp_appendU16(zip, entryCount);
    lp_appendU16(zip, entryCount);
    lp_appendU32(zip, cdSize);
    lp_appendU32(zip, cdOffset);
    lp_appendU16(zip, 0);
    return zip;
}

#pragma mark - History Hub View Controller

@interface LPHistoryHubVC : UITableViewController <UISearchResultsUpdating>
@property (nonatomic, strong) NSArray<NSDictionary *> *allMoments;
@property (nonatomic, strong) NSArray<NSDictionary *> *filteredMoments;
@property (nonatomic, assign) NSInteger segmentIndex; // 0: All/Search, 1: Bookmarks, 2: Friends, 3: Anniversaries
@property (nonatomic, strong) UISegmentedControl *segmented;
@property (nonatomic, strong) UISearchController *searchController;
@end

@implementation LPHistoryHubVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"History Hub";
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(closeTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Export ZIP" style:UIBarButtonItemStylePlain target:self action:@selector(exportTapped)];

    self.segmented = [[UISegmentedControl alloc] initWithItems:@[@"Search", @"Saved", @"Friends", @"Reel"]];
    self.segmented.selectedSegmentIndex = 0;
    [self.segmented addTarget:self action:@selector(segmentChanged) forControlEvents:UIControlEventValueChanged];
    self.tableView.tableHeaderView = self.segmented;
    self.segmented.frame = CGRectMake(0, 0, self.view.bounds.size.width, 36);

    self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.searchController.searchResultsUpdater = self;
    self.searchController.obscuresBackgroundDuringPresentation = NO;
    self.searchController.searchBar.placeholder = @"Search author, caption, or date...";
    self.navigationItem.searchController = self.searchController;

    [self reloadDataForSegment];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)segmentChanged {
    self.segmentIndex = self.segmented.selectedSegmentIndex;
    [self reloadDataForSegment];
}

- (void)reloadDataForSegment {
    if (self.segmentIndex == 0) {
        self.allMoments = [[LPConfig shared] seenMoments];
    } else if (self.segmentIndex == 1) {
        self.allMoments = [[LPConfig shared] bookmarkedMoments];
    } else if (self.segmentIndex == 3) {
        self.allMoments = [LPArchive anniversaryMoments];
    } else {
        // Friend cards aggregated from seen moments + nicknames
        NSMutableDictionary<NSString *, NSNumber *> *counts = [NSMutableDictionary dictionary];
        for (NSDictionary *m in [[LPConfig shared] seenMoments]) {
            NSString *author = m[@"author"] ?: @"Unknown";
            counts[author] = @([counts[author] integerValue] + 1);
        }
        NSDictionary *nicks = [[LPConfig shared] friendNicknames];
        NSMutableArray *cards = [NSMutableArray array];
        for (NSString *author in counts) {
            [cards addObject:@{
                @"id": author,
                @"author": author,
                @"nickname": nicks[author] ?: @"",
                @"caption": [NSString stringWithFormat:@"%@ seen moments", counts[author]],
                @"date": @"Friend Card"
            }];
        }
        self.allMoments = cards;
    }
    [self updateSearchResultsForSearchController:self.searchController];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)sc {
    NSString *q = [sc.searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].lowercaseString;
    if (q.length == 0) {
        self.filteredMoments = self.allMoments;
    } else {
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *m in self.allMoments) {
            NSString *hay = [[NSString stringWithFormat:@"%@ %@ %@ %@",
                              m[@"author"] ?: @"", m[@"nickname"] ?: @"", m[@"caption"] ?: @"", m[@"date"] ?: @""] lowercaseString];
            if ([hay containsString:q]) [out addObject:m];
        }
        self.filteredMoments = out;
    }
    [self.tableView reloadData];
}

- (void)exportTapped {
    NSArray<NSString *> *months = [LPArchive availableMonths];
    if (months.count == 0) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"No Archived Media"
                                                                   message:@"View moments in History to build your local monthly archive first."
                                                            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Monthly Media ZIP Export"
                                                                   message:@"Select a month to archive"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *month in months) {
        [sheet addAction:[UIAlertAction actionWithTitle:month style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull act) {
            NSError *err = nil;
            NSURL *zipURL = [LPArchive createZipForMonth:month error:&err];
            if (zipURL) {
                UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[zipURL] applicationActivities:nil];
                [self presentViewController:share animated:YES completion:nil];
            } else {
                UIAlertController *e = [UIAlertController alertControllerWithTitle:@"Export Failed" message:err.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
                [e addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                [self presentViewController:e animated:YES completion:nil];
            }
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)section {
    return self.filteredMoments.count;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"LPHubCell";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:cid];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    NSDictionary *m = self.filteredMoments[indexPath.row];
    NSString *author = m[@"author"] ?: @"Unknown";
    NSString *nick = [[LPConfig shared] friendNicknames][author];
    cell.textLabel.text = nick.length > 0 ? [NSString stringWithFormat:@"%@ (%@)", nick, author] : author;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@", m[@"date"] ?: @"", m[@"caption"] ?: @""];
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tv deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *m = self.filteredMoments[indexPath.row];
    if (self.segmentIndex == 2) {
        // Edit friend nickname (LocketFriendBook)
        NSString *author = m[@"author"] ?: @"";
        UIAlertController *prompt = [UIAlertController alertControllerWithTitle:author message:@"Set local friend nickname" preferredStyle:UIAlertControllerStyleAlert];
        [prompt addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.text = [[LPConfig shared] friendNicknames][author] ?: @"";
            tf.placeholder = @"Nickname";
        }];
        [prompt addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull a) {
            [[LPConfig shared] setNickname:prompt.textFields.firstObject.text forFriend:author];
            [self reloadDataForSegment];
        }]];
        [prompt addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:prompt animated:YES completion:nil];
    } else {
        [[LPConfig shared] addOrToggleBookmark:m];
        [self reloadDataForSegment];
    }
}

@end

#pragma mark - LPArchive Implementation

@implementation LPArchive

+ (void)archiveSnapshotImage:(UIImage *)image
                     caption:(NSString *)caption
                      author:(NSString *)author
                    momentID:(NSString *)momentID {
    if (!image) return;
    NSDateFormatter *mf = [[NSDateFormatter alloc] init];
    mf.dateFormat = @"yyyy-MM";
    NSString *month = [mf stringFromDate:[NSDate date]];

    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    df.dateFormat = @"yyyy-MM-dd HH:mm";
    NSString *dateStr = [df stringFromDate:[NSDate date]];

    NSString *dir = [[LPConfig mediaArchiveDirectory] stringByAppendingPathComponent:month];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];

    NSMutableCharacterSet *allowedID = [NSMutableCharacterSet alphanumericCharacterSet];
    [allowedID addCharactersInString:@"-_"];
    NSString *rawID = momentID.length > 0 ? momentID : NSUUID.UUID.UUIDString;
    NSString *safeID = [[rawID componentsSeparatedByCharactersInSet:[allowedID invertedSet]] componentsJoinedByString:@"_"];
    if (safeID.length == 0) safeID = NSUUID.UUID.UUIDString;
    if (safeID.length > 80) safeID = [safeID substringToIndex:80];
    NSString *jpgPath = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.jpg", safeID]];
    if (![[NSFileManager defaultManager] fileExistsAtPath:jpgPath]) {
        NSData *jpg = UIImageJPEGRepresentation(image, 0.88);
        if (jpg) [jpg writeToFile:jpgPath atomically:YES];
    }

    [[LPConfig shared] recordSeenMoment:@{
        @"id": safeID,
        @"author": author ?: @"Friend",
        @"caption": caption ?: @"",
        @"date": dateStr,
        @"month": month,
        @"path": jpgPath
    }];
}

+ (NSArray<NSString *> *)availableMonths {
    NSString *base = [LPConfig mediaArchiveDirectory];
    NSArray<NSString *> *items = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:base error:nil];
    NSMutableArray *months = [NSMutableArray array];
    for (NSString *it in items) {
        if (it.length == 7 && [it characterAtIndex:4] == '-') [months addObject:it];
    }
    return [[months sortedArrayUsingSelector:@selector(compare:)] reverseObjectEnumerator].allObjects;
}

+ (NSURL *)createZipForMonth:(NSString *)yearMonth error:(NSError **)error {
    NSString *dir = [[LPConfig mediaArchiveDirectory] stringByAppendingPathComponent:yearMonth];
    NSArray<NSString *> *names = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:error];
    if (!names || names.count == 0) return nil;

    NSMutableArray<NSString *> *paths = [NSMutableArray array];
    for (NSString *n in names) {
        if ([n hasPrefix:@"."]) continue;
        [paths addObject:[dir stringByAppendingPathComponent:n]];
    }
    NSData *zipData = lp_buildZipFromFiles(paths);
    NSString *outPath = [NSTemporaryDirectory() stringByAppendingPathComponent:
                         [NSString stringWithFormat:@"Locket_%@.zip", yearMonth]];
    if (![zipData writeToFile:outPath atomically:YES]) return nil;
    return [NSURL fileURLWithPath:outPath];
}

+ (NSArray<NSDictionary *> *)anniversaryMoments {
    NSDateFormatter *md = [[NSDateFormatter alloc] init];
    md.dateFormat = @"-MM-dd";
    NSString *todayMD = [md stringFromDate:[NSDate date]];
    NSDateFormatter *yr = [[NSDateFormatter alloc] init];
    yr.dateFormat = @"yyyy";
    NSString *thisYear = [yr stringFromDate:[NSDate date]];

    NSMutableArray *matches = [NSMutableArray array];
    for (NSDictionary *m in [[LPConfig shared] seenMoments]) {
        NSString *d = m[@"date"] ?: @"";
        if ([d containsString:todayMD] && ![d hasPrefix:thisYear]) {
            [matches addObject:m];
        }
    }
    if (matches.count == 0) {
        // Fallback: surface up to 10 most recent seen moments as a photo reel
        NSArray *seen = [[LPConfig shared] seenMoments];
        return [seen subarrayWithRange:NSMakeRange(0, MIN(seen.count, 10))];
    }
    return matches;
}

+ (void)presentHistoryHubFromViewController:(UIViewController *)vc {
    LPHistoryHubVC *hub = [[LPHistoryHubVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:hub];
    [vc presentViewController:nav animated:YES completion:nil];
}

@end
