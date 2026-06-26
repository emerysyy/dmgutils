//
//  DMGManager.mm
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import "DMGManager.h"
#import "DMGManagerDelegate.h"
#import "DMGInfo.h"
#import "DMGError.h"
#import "DMGCreateEngine.h"
#import "DMGAttachEngine.h"
#import "DMGEventMonitor.h"

NS_ASSUME_NONNULL_BEGIN

@interface DMGManager () <DMGManagerDelegate>
{
    DMGManagerState _state;
    NSMutableDictionary<NSString *, DMGInfo *> *_attachedDisks;
    dispatch_queue_t _syncQueue;
}

@property (nonatomic, strong) DMGCreateEngine *createEngine;
@property (nonatomic, strong) DMGAttachEngine *attachEngine;
@property (nonatomic, strong) DMGEventMonitor *eventMonitor;

@end

@implementation DMGManager

@synthesize delegate = _delegate;
@synthesize completionQueue = _completionQueue;

#pragma mark - Initialization

+ (DMGManager *)sharedManager {
    static DMGManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[self alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _state = DMGManagerStateIdle;
        _attachedDisks = [NSMutableDictionary dictionary];
        _syncQueue = dispatch_queue_create("com.diskmanager.manager.sync", DISPATCH_QUEUE_SERIAL);
        _completionQueue = dispatch_get_main_queue();

        _createEngine = [[DMGCreateEngine alloc] init];
        _attachEngine = [[DMGAttachEngine alloc] init];
        _eventMonitor = [[DMGEventMonitor alloc] init];
        _eventMonitor.delegate = self;

        [_eventMonitor startMonitoringWithCompletionQueue:_completionQueue];
    }
    return self;
}

- (void)dealloc {
    [_eventMonitor stopMonitoring];
}

#pragma mark - DMGManagerProtocol Properties

- (void)setDelegate:(id<DMGManagerDelegate> _Nullable)delegate {
    dispatch_sync(_syncQueue, ^{
        self->_delegate = delegate;
    });
}

- (id<DMGManagerDelegate> _Nullable)delegate {
    __block id<DMGManagerDelegate> result;
    dispatch_sync(_syncQueue, ^{
        result = self->_delegate;
    });
    return result;
}

- (void)setCompletionQueue:(nullable dispatch_queue_t)completionQueue {
    dispatch_sync(_syncQueue, ^{
        self->_completionQueue = completionQueue ?: dispatch_get_main_queue();
    });
}

- (nullable dispatch_queue_t)completionQueue {
    __block dispatch_queue_t q;
    dispatch_sync(_syncQueue, ^{
        q = self->_completionQueue;
    });
    return q;
}

- (NSDictionary<NSString *, DMGInfo *> *)attachedDisks {
    __block NSDictionary *result;
    dispatch_sync(_syncQueue, ^{
        result = [self->_attachedDisks copy];
    });
    return result;
}

#pragma mark - State Management

- (DMGManagerState)state {
    __block DMGManagerState s;
    dispatch_sync(_syncQueue, ^{
        s = self->_state;
    });
    return s;
}

- (BOOL)transitionToState:(DMGManagerState)newState fromState:(DMGManagerState)expected {
    __block BOOL ok = NO;
    dispatch_sync(_syncQueue, ^{
        if (self->_state == expected) {
            self->_state = newState;
            ok = YES;
        }
    });
    return ok;
}

- (void)resetState {
    dispatch_sync(_syncQueue, ^{
        self->_state = DMGManagerStateIdle;
    });
}

#pragma mark - Create

- (void)createImageAtPath:(NSString *)destinationPath
                sizeBytes:(uint64_t)sizeBytes
               volumeName:(NSString *)volumeName
               filesystem:(DMGFilesystem)filesystem
                 diskType:(DMGDiskType)diskType
               encryption:(nullable DMGEncryption)encryption
                 password:(nullable NSString *)password
               completion:(void (^)(DMGInfo *_Nullable, NSError *_Nullable))completion {
    if (![self transitionToState:DMGManagerStateCreating fromState:DMGManagerStateIdle]) {
        [self dispatchOnCompletionQueue:^{
            if (completion) {
                completion(nil, [NSError dmg_errorWithCode:DMGErrorBusy
                                                 userInfo:@{NSLocalizedDescriptionKey:
                                                                @"Another operation is in progress"}]);
            }
        }];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [self.createEngine createImageAtPath:destinationPath
                               sizeBytes:sizeBytes
                              volumeName:volumeName
                              filesystem:filesystem
                                diskType:diskType
                              encryption:encryption
                                password:password
                              completion:^(DMGInfo *info, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        [strongSelf resetState];

        if (error) {
            [strongSelf forwardErrorToDelegate:error imagePath:destinationPath];
        }

        [strongSelf dispatchOnCompletionQueue:^{
            if (completion) {
                completion(info, error);
            }
        }];
    }];
}

#pragma mark - Attach

- (void)attachImageAtPath:(NSString *)imagePath
                 password:(nullable NSString *)password
                 noBrowse:(BOOL)noBrowse
                 readonly:(BOOL)readonly
                 noVerify:(BOOL)noVerify
               noAutoFsck:(BOOL)noAutoFsck
                mountPoint:(nullable NSString *)mountPoint
               completion:(void (^)(DMGInfo *_Nullable, NSError *_Nullable))completion {
    if (![self transitionToState:DMGManagerStateAttaching fromState:DMGManagerStateIdle]) {
        [self dispatchOnCompletionQueue:^{
            if (completion) {
                completion(nil, [NSError dmg_errorWithCode:DMGErrorBusy
                                                 userInfo:@{NSLocalizedDescriptionKey:
                                                                @"Another operation is in progress"}]);
            }
        }];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [self.attachEngine attachImageAtPath:imagePath
                                password:password
                                noBrowse:noBrowse
                                readonly:readonly
                                noVerify:noVerify
                              noAutoFsck:noAutoFsck
                               mountPoint:mountPoint
                              completion:^(DMGInfo *info, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        [strongSelf resetState];

        if (info) {
            [strongSelf addAttachedDisk:info];
        }

        if (error) {
            [strongSelf forwardErrorToDelegate:error imagePath:imagePath];
        }

        if (info) {
            [strongSelf forwardAttachToDelegate:info];
        }

        [strongSelf dispatchOnCompletionQueue:^{
            if (completion) {
                completion(info, error);
            }
        }];
    }];
}

#pragma mark - Detach

- (void)detachDiskWithBSDName:(NSString *)bsdName
                        force:(BOOL)force
                   completion:(void (^)(NSError *_Nullable))completion {
    if (![self transitionToState:DMGManagerStateDetaching fromState:DMGManagerStateIdle]) {
        [self dispatchOnCompletionQueue:^{
            if (completion) {
                completion([NSError dmg_errorWithCode:DMGErrorBusy
                                            userInfo:@{NSLocalizedDescriptionKey:
                                                           @"Another operation is in progress"}]);
            }
        }];
        return;
    }

    NSString *resolvedBSDName = [self resolvedBSDNameFromIdentifier:bsdName];
    DMGInfo *detachingInfo = [self infoForBSDName:resolvedBSDName];
    if (resolvedBSDName.length == 0) {
        [self resetState];
        [self dispatchOnCompletionQueue:^{
            if (completion) {
                completion([NSError dmg_errorWithCode:DMGErrorNotMounted
                                            userInfo:@{NSLocalizedDescriptionKey:
                                                           [NSString stringWithFormat:@"Disk not found for %@", bsdName]}]);
            }
        }];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [self.attachEngine detachBSDName:resolvedBSDName
                               force:force
                          targetPath:detachingInfo.mountPath
                          completion:^(NSError *error, BOOL usedForce) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        if (error) {
            [strongSelf forwardErrorToDelegate:error imagePath:nil];
        } else {
            DMGInfo *detachedInfo = [strongSelf removeAttachedDiskForBSDName:resolvedBSDName];
            if (detachedInfo) {
                [strongSelf forwardDetachToDelegate:detachedInfo forced:usedForce];
            }
        }

        [strongSelf resetState];

        [strongSelf dispatchOnCompletionQueue:^{
            if (completion) {
                completion(error);
            }
        }];
    }];
}

#pragma mark - Delete

- (void)deleteImageAtPath:(NSString *)imagePath
               completion:(void (^)(NSError *_Nullable))completion {
    DMGInfo *existingInfo = [self infoForImageAtPath:imagePath];

    if (existingInfo && existingInfo.bsdName) {
        __weak typeof(self) weakSelf = self;
        [self detachDiskWithBSDName:existingInfo.bsdName
                              force:YES
                         completion:^(NSError *detachError) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (detachError) {
                [strongSelf dispatchOnCompletionQueue:^{
                    if (completion) completion(detachError);
                }];
                return;
            }
            [strongSelf deleteImageFile:imagePath completion:completion];
        }];
    } else {
        [self deleteImageFile:imagePath completion:completion];
    }
}

- (void)deleteImageFile:(NSString *)imagePath
            completion:(void (^)(NSError *_Nullable))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager];

        BOOL isDir = NO;
        if (![fm fileExistsAtPath:imagePath isDirectory:&isDir]) {
            [self dispatchOnCompletionQueue:^{
                if (completion) {
                    completion([NSError dmg_errorWithCode:DMGErrorImageNotFound
                                                userInfo:@{NSLocalizedDescriptionKey:
                                                               [NSString stringWithFormat:@"Image not found at %@", imagePath]}]);
                }
            }];
            return;
        }

        NSError *error = nil;
        if (![fm removeItemAtPath:imagePath error:&error]) {
            [self dispatchOnCompletionQueue:^{
                if (completion) {
                    completion([NSError dmg_errorWithCode:DMGErrorPermissionDenied
                                         underlyingError:error
                                                 message:@"Failed to delete image"]);
                }
            }];
            return;
        }

        [self removeAttachedDiskForImagePath:imagePath];

        [self dispatchOnCompletionQueue:^{
            if (completion) {
                completion(nil);
            }
        }];
    });
}

#pragma mark - Query

- (BOOL)isDiskAttachedAtPath:(NSString *)imagePath {
    __block BOOL found = NO;
    dispatch_sync(_syncQueue, ^{
        found = (self->_attachedDisks[imagePath] != nil);
    });
    return found;
}

- (nullable DMGInfo *)infoForImageAtPath:(NSString *)imagePath {
    __block DMGInfo *info = nil;
    dispatch_sync(_syncQueue, ^{
        info = [self->_attachedDisks[imagePath] copy];
    });
    return info;
}

- (nullable DMGInfo *)infoForBSDName:(NSString *)bsdName {
    __block DMGInfo *matchedInfo = nil;
    dispatch_sync(_syncQueue, ^{
        for (DMGInfo *info in self->_attachedDisks.allValues) {
            if ([info.bsdName isEqualToString:bsdName]) {
                matchedInfo = [info copy];
                return;
            }
        }
    });
    return matchedInfo;
}

#pragma mark - Attached Disks Management

- (void)addAttachedDisk:(DMGInfo *)info {
    dispatch_sync(_syncQueue, ^{
        self->_attachedDisks[info.imagePath] = [info copy];
    });
}

- (nullable DMGInfo *)removeAttachedDiskForBSDName:(NSString *)bsdName {
    __block DMGInfo *removedInfo = nil;
    dispatch_sync(_syncQueue, ^{
        NSString *keyToRemove = nil;
        for (NSString *key in self->_attachedDisks) {
            DMGInfo *info = self->_attachedDisks[key];
            if ([info.bsdName isEqualToString:bsdName]) {
                keyToRemove = key;
                removedInfo = [info copy];
                break;
            }
        }
        if (keyToRemove) {
            [self->_attachedDisks removeObjectForKey:keyToRemove];
        }
    });
    return removedInfo;
}

- (void)removeAttachedDiskForImagePath:(NSString *)imagePath {
    dispatch_sync(_syncQueue, ^{
        [self->_attachedDisks removeObjectForKey:imagePath];
    });
}

#pragma mark - Delegate Forwarding

- (void)forwardAttachToDelegate:(DMGInfo *)info {
    id<DMGManagerDelegate> del = self.delegate;
    if ([del respondsToSelector:@selector(dmgManager:didAttachDisk:)]) {
        [self dispatchOnCompletionQueue:^{
            [del dmgManager:self didAttachDisk:info];
        }];
    }
}

- (void)forwardDetachToDelegate:(DMGInfo *)info forced:(BOOL)forced {
    id<DMGManagerDelegate> del = self.delegate;
    if ([del respondsToSelector:@selector(dmgManager:didDetachDisk:forced:)]) {
        [self dispatchOnCompletionQueue:^{
            [del dmgManager:self didDetachDisk:info forced:forced];
        }];
    }
}

- (void)forwardDetachForBSDName:(NSString *)bsdName forced:(BOOL)forced {
    __block DMGInfo *detachedInfo = nil;
    dispatch_sync(_syncQueue, ^{
        for (DMGInfo *info in self->_attachedDisks.allValues) {
            if ([info.bsdName isEqualToString:bsdName]) {
                detachedInfo = [info copy];
                return;
            }
        }
    });
    if (detachedInfo) {
        [self forwardDetachToDelegate:detachedInfo forced:forced];
    }
}

- (void)forwardErrorToDelegate:(NSError *)error imagePath:(nullable NSString *)imagePath {
    id<DMGManagerDelegate> del = self.delegate;
    if ([del respondsToSelector:@selector(dmgManager:didFailWithError:imagePath:)]) {
        [self dispatchOnCompletionQueue:^{
            [del dmgManager:self didFailWithError:error imagePath:imagePath];
        }];
    }
}

#pragma mark - DMGManagerDelegate (from EventMonitor)

- (void)dmgManager:(DMGManager *_Nullable)manager diskAppeared:(DMGInfo *)info {
    id<DMGManagerDelegate> del = self.delegate;
    if ([del respondsToSelector:@selector(dmgManager:diskAppeared:)]) {
        [self dispatchOnCompletionQueue:^{
            [del dmgManager:self diskAppeared:info];
        }];
    }
}

- (void)dmgManager:(DMGManager *_Nullable)manager diskDisappeared:(DMGInfo *)info {
    [self removeAttachedDiskForBSDName:info.bsdName];

    id<DMGManagerDelegate> del = self.delegate;
    if ([del respondsToSelector:@selector(dmgManager:diskDisappeared:)]) {
        [self dispatchOnCompletionQueue:^{
            [del dmgManager:self diskDisappeared:info];
        }];
    }
}

- (nullable NSString *)resolvedBSDNameFromIdentifier:(NSString *)identifier {
    if (identifier.length == 0) {
        return nil;
    }

    if ([identifier hasPrefix:@"/dev/"]) {
        return identifier.lastPathComponent;
    }

    if ([identifier hasPrefix:@"/"]) {
        __block NSString *resolvedName = nil;
        dispatch_sync(_syncQueue, ^{
            for (DMGInfo *info in self->_attachedDisks.allValues) {
                if ([info.mountPath isEqualToString:identifier]) {
                    resolvedName = [info.bsdName copy];
                    return;
                }
            }
        });
        return resolvedName;
    }

    return identifier;
}

#pragma mark - Utility

- (void)dispatchOnCompletionQueue:(void (^)(void))block {
    dispatch_queue_t q = self.completionQueue;
    if (q) {
        dispatch_async(q, block);
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

@end

NS_ASSUME_NONNULL_END
