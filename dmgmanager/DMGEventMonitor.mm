//
//  DMGEventMonitor.mm
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import "DMGEventMonitor.h"
#import "DMGInfo.h"
#import "DMGManagerDelegate.h"

NS_ASSUME_NONNULL_BEGIN

// Forward declaration of callback functions
static void _DiskAppearedCallback(DADiskRef disk, void *context);
static void _DiskDisappearedCallback(DADiskRef disk, void *context);

@interface DMGEventMonitor ()
@property (nonatomic, assign) DASessionRef session;
@property (nonatomic, strong) dispatch_queue_t monitorQueue;
@property (nonatomic, strong) dispatch_queue_t completionQueue;
@property (nonatomic, assign) BOOL monitoring;
@property (nonatomic, strong) NSMutableArray<DMGInfo *> *discovered;
@end

@implementation DMGEventMonitor

- (instancetype)init {
    self = [super init];
    if (self) {
        _discovered = [NSMutableArray array];
        _session = NULL;
        _monitoring = NO;
    }
    return self;
}

- (void)dealloc {
    [self stopMonitoring];
}

- (void)startMonitoringWithCompletionQueue:(nullable dispatch_queue_t)queue {
    if (_monitoring) return;

    _completionQueue = queue ?: dispatch_get_main_queue();
    _monitorQueue = dispatch_queue_create("com.diskmanager.event-monitor", DISPATCH_QUEUE_SERIAL);

    _session = DASessionCreate(kCFAllocatorDefault);
    if (!_session) {
        NSLog(@"DMGEventMonitor: Failed to create DASession");
        return;
    }

    DASessionSetDispatchQueue(_session, _monitorQueue);
    DARegisterDiskAppearedCallback(_session, NULL, _DiskAppearedCallback, (__bridge void *)self);
    DARegisterDiskDisappearedCallback(_session, NULL, _DiskDisappearedCallback, (__bridge void *)self);

    _monitoring = YES;
}

- (void)stopMonitoring {
    if (!_monitoring) return;

    _monitoring = NO;

    if (_session) {
        DAUnregisterCallback(_session, reinterpret_cast<void *>(_DiskAppearedCallback), (__bridge void *)self);
        DAUnregisterCallback(_session, reinterpret_cast<void *>(_DiskDisappearedCallback), (__bridge void *)self);
        DASessionSetDispatchQueue(_session, NULL);
        CFRelease(_session);
        _session = NULL;
    }

    _monitorQueue = nil;
}

- (BOOL)isMonitoring {
    return _monitoring;
}

- (NSArray<DMGInfo *> *)discoveredDisks {
    @synchronized (_discovered) {
        return [_discovered copy];
    }
}

#pragma mark - Event Handlers

- (void)handleDiskAppeared:(DADiskRef)disk {
    DMGInfo *info = [self infoFromDADisk:disk];
    if (!info) return;

    @synchronized (_discovered) {
        [_discovered addObject:info];
    }

    [self notifyDelegate:^{
        if ([self.delegate respondsToSelector:@selector(dmgManager:diskAppeared:)]) {
            [self.delegate dmgManager:(DMGManager *)nil diskAppeared:info];
        }
    }];
}

- (void)handleDiskDisappeared:(DADiskRef)disk {
    DMGInfo *info = [self infoFromDADisk:disk];
    if (!info) return;

    @synchronized (_discovered) {
        NSIndexSet *indexes = [_discovered indexesOfObjectsPassingTest:^BOOL(DMGInfo *candidate, NSUInteger idx, BOOL *stop) {
            return [candidate.bsdName isEqualToString:info.bsdName];
        }];
        if (indexes.count > 0) {
            [_discovered removeObjectsAtIndexes:indexes];
        }
    }

    [self notifyDelegate:^{
        if ([self.delegate respondsToSelector:@selector(dmgManager:diskDisappeared:)]) {
            [self.delegate dmgManager:(DMGManager *)nil diskDisappeared:info];
        }
    }];
}

- (DMGInfo *)infoFromDADisk:(DADiskRef)disk {
    NSDictionary *desc = (__bridge_transfer NSDictionary *)DADiskCopyDescription(disk);
    if (!desc) return nil;

    DMGInfo *info = [[DMGInfo alloc] init];

    const char *bsdPath = DADiskGetBSDName(disk);
    if (bsdPath) {
        info.bsdName = [NSString stringWithUTF8String:bsdPath];
        info.bsdDevice = [@"/dev" stringByAppendingPathComponent:info.bsdName];
    }

    id volumePath = desc[(__bridge NSString *)kDADiskDescriptionVolumePathKey];
    if ([volumePath isKindOfClass:[NSURL class]]) {
        info.mountPath = [(NSURL *)volumePath path];
    } else if ([volumePath isKindOfClass:[NSString class]]) {
        info.mountPath = volumePath;
    }

    info.volumeKind = desc[(__bridge NSString *)kDADiskDescriptionMediaKindKey];
    info.isEncrypted = [desc[(__bridge NSString *)kDADiskDescriptionVolumeKindKey] isEqualToString:@"encrypted"];

    NSNumber *mediaSize = desc[(__bridge NSString *)kDADiskDescriptionMediaSizeKey];
    if (mediaSize) {
        info.sizeBytes = [mediaSize unsignedLongLongValue];
    }

    return info;
}

- (void)notifyDelegate:(void (^)(void))block {
    if (_completionQueue) {
        dispatch_async(_completionQueue, block);
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

@end

#pragma mark - C Callbacks

static void _DiskAppearedCallback(DADiskRef disk, void *context) {
    DMGEventMonitor *monitor = (__bridge DMGEventMonitor *)context;
    [monitor handleDiskAppeared:disk];
}

static void _DiskDisappearedCallback(DADiskRef disk, void *context) {
    DMGEventMonitor *monitor = (__bridge DMGEventMonitor *)context;
    [monitor handleDiskDisappeared:disk];
}

NS_ASSUME_NONNULL_END
