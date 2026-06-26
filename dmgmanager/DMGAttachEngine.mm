//
//  DMGAttachEngine.mm
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import "DMGAttachEngine.h"
#import "DMGInfo.h"
#import "DMGError.h"
#import "DMGRunTask.h"

NS_ASSUME_NONNULL_BEGIN

// MARK: - C Callback Context Structs

/// DADiskMount 回调上下文
struct DAMountContext {
    __unsafe_unretained DMGInfo *info;
    __unsafe_unretained DMGAttachEngine *engine;
    BOOL completed;
    BOOL success;
};

/// DADiskUnmount 回调上下文
struct DAUnmountContext {
    BOOL completed;
    BOOL success;
};

static void _DAMountCallback(DADiskRef disk, DADissenterRef dissenter, void *context) {
    struct DAMountContext *ctx = (struct DAMountContext *)context;
    ctx->completed = YES;

    if (dissenter == NULL) {
        NSDictionary *desc = (__bridge_transfer NSDictionary *)DADiskCopyDescription(disk);
        NSString *volumePath = desc[(__bridge NSString *)kDADiskDescriptionVolumePathKey];
        if (volumePath.length > 0 && ctx->info.mountPath == nil) {
            ctx->info.mountPath = volumePath;
        }
        ctx->success = YES;
    } else {
        ctx->success = NO;
    }

    CFRunLoopStop(CFRunLoopGetCurrent());
}

static void _DAUnmountCallback(DADiskRef disk, DADissenterRef dissenter, void *context) {
    struct DAUnmountContext *ctx = (struct DAUnmountContext *)context;
    ctx->completed = YES;
    ctx->success = (dissenter == NULL);
    CFRunLoopStop(CFRunLoopGetCurrent());
}

// MARK: - DMGAttachEngine

@interface DMGAttachEngine ()
@property (nonatomic, strong) DMGRunTask *runTask;
@property (nonatomic, strong) dispatch_queue_t queue;
@end

@implementation DMGAttachEngine

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = dispatch_queue_create("com.diskmanager.attach-engine", DISPATCH_QUEUE_SERIAL);
        _runTask = [[DMGRunTask alloc] init];
    }
    return self;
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
    dispatch_async(_queue, ^{
        DMGInfo *info = nil;
        NSError *error = nil;

        BOOL ok = [self performHDIAttach:imagePath
                                password:password
                                noBrowse:noBrowse
                                readonly:readonly
                                noVerify:noVerify
                              noAutoFsck:noAutoFsck
                               mountPoint:mountPoint
                                    info:&info
                                   error:&error];

        if (!ok || error) {
            [self dispatchCallback:completion info:nil error:error];
            return;
        }

        if (info.mountPath.length > 0 || info.bsdName.length == 0) {
            [self dispatchCallback:completion info:info error:nil];
            return;
        }

        NSError *mountError = [self performDAMount:info];
        if (mountError) {
            [self performHDIDetachForce:info.bsdName];
            [self dispatchCallback:completion info:nil error:mountError];
            return;
        }

        [self dispatchCallback:completion info:info error:nil];
    });
}

- (void)cancel {
    dispatch_async(_queue, ^{
        [self.runTask cancel];
    });
}

#pragma mark - Detach

- (void)detachBSDName:(NSString *)bsdName
                force:(BOOL)force
           targetPath:(nullable NSString *)targetPath
           completion:(void (^)(NSError *_Nullable, BOOL))completion {
    dispatch_async(_queue, ^{
        NSError *error = nil;
        BOOL usedForce = force;

        if (!force) {
            error = [self performDAUnmount:bsdName];
        }

        if (force || error) {
            usedForce = YES;
            [self forceKillProcessesUsingPath:targetPath];
            if ([self performHDIDetachForce:bsdName]) {
                error = nil;
            } else if (error == nil) {
                error = [NSError dmg_errorWithCode:DMGErrorDAUnmountDissented
                                        userInfo:@{NSLocalizedDescriptionKey:
                                                       @"hdiutil detach -force also failed"}];
            }
        }

        [self dispatchCallback:completion error:error usedForce:usedForce];
    });
}

#pragma mark - hdiutil attach (Step 1)

- (BOOL)performHDIAttach:(NSString *)imagePath
                password:(nullable NSString *)password
                noBrowse:(BOOL)noBrowse
                readonly:(BOOL)readonly
                noVerify:(BOOL)noVerify
              noAutoFsck:(BOOL)noAutoFsck
               mountPoint:(nullable NSString *)mountPoint
                    info:(DMGInfo *_Nullable __autoreleasing *_Nullable)outInfo
                   error:(NSError *_Nullable __autoreleasing *_Nullable)outError {
    NSMutableArray *args = [NSMutableArray array];
    [args addObject:@"attach"];
    [args addObject:@"-plist"];

    if (noBrowse) {
        [args addObject:@"-nobrowse"];
    }
    if (readonly) {
        [args addObject:@"-readonly"];
    }
    if (noVerify) {
        [args addObject:@"-noverify"];
    }
    if (noAutoFsck) {
        [args addObject:@"-noautofsck"];
    }
    if (password.length > 0) {
        [args addObject:@"-stdinpass"];
    }
    if (mountPoint.length > 0) {
        [args addObject:@"-mountpoint"];
        [args addObject:mountPoint];
    }

    [args addObject:imagePath];

    DMGRunTaskResult *taskResult = [self.runTask runExecutableAtPath:@"/usr/bin/hdiutil"
                                                            arguments:args
                                                           stdinString:password];

    if (!taskResult.isLaunchSuccessful) {
        if (outError) *outError = [NSError dmg_errorWithCode:DMGErrorHDIUtilFailed
                                             underlyingError:taskResult.launchError
                                                     message:@"Failed to launch hdiutil attach"];
        return NO;
    }

    if (taskResult.terminationStatus != 0) {
        NSString *stderrStr = [[NSString alloc] initWithData:taskResult.standardError
                                                    encoding:NSUTF8StringEncoding];
        NSError *err = [NSError dmg_errorWithHDIUtilExitCode:taskResult.terminationStatus taskError:nil];
        NSMutableDictionary *info = [err.userInfo mutableCopy] ?: [NSMutableDictionary dictionary];
        if (stderrStr.length > 0) {
            info[@"hdiutil_stderr"] = stderrStr;
            if ([stderrStr localizedCaseInsensitiveContainsString:@"Authentication"]) {
                if (outError) *outError = [NSError dmg_errorWithCode:DMGErrorAuthenticationFailed
                                                            userInfo:info];
                return NO;
            }
        }
        if (outError) *outError = [NSError errorWithDomain:err.domain code:err.code userInfo:info];
        return NO;
    }

    NSData *plistData = taskResult.standardOutput;
    NSError *parseError = nil;
    NSDictionary *plist = [NSPropertyListSerialization propertyListWithData:plistData
                                                                    options:NSPropertyListImmutable
                                                                     format:NULL
                                                                      error:&parseError];
    if (!plist) {
        if (outError) *outError = [NSError dmg_errorWithCode:DMGErrorPlistParseFailed
                                             underlyingError:parseError
                                                     message:@"Failed to parse hdiutil attach plist"];
        return NO;
    }

    NSArray *entities = plist[@"system-entities"];
    if (![entities isKindOfClass:[NSArray class]] || entities.count == 0) {
        if (outError) *outError = [NSError dmg_errorWithCode:DMGErrorMissingSystemEntities
                                                    userInfo:@{NSLocalizedDescriptionKey:
                                                                   @"hdiutil attach returned empty system-entities"}];
        return NO;
    }

    DMGInfo *result = [[DMGInfo alloc] init];
    result.imagePath = imagePath;

    for (NSDictionary *entry in entities) {
        NSString *devEntry = entry[@"dev-entry"];
        NSString *mountPoint = entry[@"mount-point"];
        NSString *contentHint = entry[@"content-hint"];

        if (mountPoint.length > 0 && devEntry.length > 0) {
            result.bsdDevice = [devEntry copy];
            result.bsdName = [devEntry.lastPathComponent copy];
            result.mountPath = [mountPoint copy];
            if (contentHint.length > 0) {
                result.volumeKind = [contentHint copy];
            }
            continue;
        }

        if (result.bsdDevice.length == 0 && devEntry.length > 0) {
            result.bsdDevice = [devEntry copy];
            result.bsdName = [devEntry.lastPathComponent copy];
        }
        if (result.volumeKind.length == 0 && contentHint.length > 0) {
            result.volumeKind = [contentHint copy];
        }
    }

    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *attrs = [fm attributesOfItemAtPath:imagePath error:NULL];
    if (attrs) {
        result.sizeBytes = [attrs fileSize];
    }

    if (outInfo) *outInfo = result;
    return YES;
}

#pragma mark - DADiskMount (Step 2)

- (NSError *)performDAMount:(DMGInfo *)info {
    DASessionRef session = DASessionCreate(kCFAllocatorDefault);
    if (!session) {
        return [NSError dmg_errorWithCode:DMGErrorDADiskCreateFailed
                                userInfo:@{NSLocalizedDescriptionKey: @"Failed to create DASession"}];
    }

    DASessionScheduleWithRunLoop(session, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);

    const char *bsdPath = [info.bsdDevice fileSystemRepresentation];
    DADiskRef disk = DADiskCreateFromBSDName(kCFAllocatorDefault, session, bsdPath);
    if (!disk) {
        DASessionUnscheduleFromRunLoop(session, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
        CFRelease(session);
        return [NSError dmg_errorWithCode:DMGErrorDADiskCreateFailed
                                userInfo:@{NSLocalizedDescriptionKey:
                                               [NSString stringWithFormat:@"Failed to create DADiskRef for %@", info.bsdDevice]}];
    }

    struct DAMountContext ctx;
    ctx.info = info;
    ctx.engine = self;
    ctx.completed = NO;
    ctx.success = NO;

    DADiskMount(disk, NULL, kDADiskMountOptionDefault, _DAMountCallback, &ctx);

    NSDate *timeout = [NSDate dateWithTimeIntervalSinceNow:30.0];
    while (!ctx.completed && [timeout timeIntervalSinceNow] > 0) {
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.1, false);
    }

    NSError *resultError = nil;
    if (!ctx.completed) {
        DADiskUnmount(disk, kDADiskUnmountOptionDefault, NULL, NULL);
        resultError = [NSError dmg_errorWithCode:DMGErrorTimeout
                                       userInfo:@{NSLocalizedDescriptionKey: @"DADiskMount timed out after 30s"}];
    } else if (!ctx.success) {
        resultError = [NSError dmg_errorWithCode:DMGErrorDAMountDissented
                                       userInfo:@{NSLocalizedDescriptionKey:
                                                      [NSString stringWithFormat:@"DADiskMount failed for %@", info.bsdDevice]}];
    }

    CFRelease(disk);
    DASessionUnscheduleFromRunLoop(session, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
    CFRelease(session);

    return resultError;
}

#pragma mark - DADiskUnmount

- (NSError *)performDAUnmount:(NSString *)bsdName {
    DASessionRef session = DASessionCreate(kCFAllocatorDefault);
    if (!session) {
        return [NSError dmg_errorWithCode:DMGErrorDAUnmountDissented
                                userInfo:@{NSLocalizedDescriptionKey: @"Failed to create DASession"}];
    }

    DASessionScheduleWithRunLoop(session, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);

    NSString *devPath = [NSString stringWithFormat:@"/dev/%@", bsdName];
    const char *bsdPath = [devPath fileSystemRepresentation];
    DADiskRef disk = DADiskCreateFromBSDName(kCFAllocatorDefault, session, bsdPath);

    if (!disk) {
        DASessionUnscheduleFromRunLoop(session, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
        CFRelease(session);
        return [NSError dmg_errorWithCode:DMGErrorDADiskCreateFailed
                                userInfo:@{NSLocalizedDescriptionKey:
                                               [NSString stringWithFormat:@"Failed to create DADiskRef for %@", devPath]}];
    }

    struct DAUnmountContext ctx;
    ctx.completed = NO;
    ctx.success = NO;

    DADiskUnmount(disk, kDADiskUnmountOptionDefault, _DAUnmountCallback, &ctx);

    NSDate *timeout = [NSDate dateWithTimeIntervalSinceNow:15.0];
    while (!ctx.completed && [timeout timeIntervalSinceNow] > 0) {
        CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.1, false);
    }

    NSError *resultError = nil;
    if (!ctx.completed) {
        resultError = [NSError dmg_errorWithCode:DMGErrorTimeout
                                       userInfo:@{NSLocalizedDescriptionKey: @"DADiskUnmount timed out after 15s"}];
    } else if (!ctx.success) {
        resultError = [NSError dmg_errorWithCode:DMGErrorDAUnmountDissented
                                       userInfo:@{NSLocalizedDescriptionKey:
                                                      [NSString stringWithFormat:@"DADiskUnmount failed for %@", devPath]}];
    }

    CFRelease(disk);
    DASessionUnscheduleFromRunLoop(session, CFRunLoopGetCurrent(), kCFRunLoopDefaultMode);
    CFRelease(session);

    return resultError;
}

#pragma mark - hdiutil detach -force (Fallback)

- (BOOL)performHDIDetachForce:(NSString *)bsdName {
    NSString *devPath = [NSString stringWithFormat:@"/dev/%@", bsdName];
    DMGRunTaskResult *taskResult = [self.runTask runExecutableAtPath:@"/usr/bin/hdiutil"
                                                            arguments:@[@"detach", @"-force", devPath]
                                                           stdinString:nil];
    return taskResult.isLaunchSuccessful && taskResult.terminationStatus == 0;
}

#pragma mark - Helpers

- (void)forceKillProcessesUsingPath:(nullable NSString *)targetPath {
    if (targetPath.length == 0) {
        return;
    }

    NSString *standardPath = [[targetPath stringByStandardizingPath] stringByResolvingSymlinksInPath];
    if (standardPath.length == 0) {
        return;
    }

    NSArray<NSString *> *pids = [self processIdentifiersMatchingPath:standardPath];
    [self sendSignal:@"-15" toProcessIdentifiers:pids];

    [NSThread sleepForTimeInterval:2.0];

    NSArray<NSString *> *remainingPids = [self processIdentifiersMatchingPath:standardPath];
    [self sendSignal:@"-9" toProcessIdentifiers:remainingPids];
}

- (NSArray<NSString *> *)processIdentifiersMatchingPath:(NSString *)path {
    DMGRunTaskResult *taskResult = [self.runTask runExecutableAtPath:@"/usr/bin/pgrep"
                                                            arguments:@[@"-f", path]
                                                           stdinString:nil];
    if (!taskResult.isLaunchSuccessful || taskResult.terminationStatus != 0) {
        return @[];
    }

    NSString *output = [[NSString alloc] initWithData:taskResult.standardOutput encoding:NSUTF8StringEncoding];
    NSMutableArray<NSString *> *pids = [NSMutableArray array];
    [output enumerateLinesUsingBlock:^(NSString *line, BOOL *stop) {
        NSString *pid = [line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (pid.length > 0 && pid.integerValue != NSProcessInfo.processInfo.processIdentifier) {
            [pids addObject:pid];
        }
    }];
    return [pids copy];
}

- (void)sendSignal:(NSString *)signal toProcessIdentifiers:(NSArray<NSString *> *)pids {
    if (pids.count == 0) {
        return;
    }

    NSMutableArray<NSString *> *arguments = [NSMutableArray arrayWithObject:signal];
    [arguments addObjectsFromArray:pids];
    [self.runTask runExecutableAtPath:@"/bin/kill" arguments:arguments stdinString:nil];
}

- (void)dispatchCallback:(void (^)(DMGInfo *_Nullable, NSError *_Nullable))completion info:(nullable DMGInfo *)info error:(nullable NSError *)error {
    if (completion) {
        completion(info, error);
    }
}

- (void)dispatchCallback:(void (^)(NSError *_Nullable, BOOL))completion error:(nullable NSError *)error usedForce:(BOOL)usedForce {
    if (completion) {
        completion(error, usedForce);
    }
}

@end

NS_ASSUME_NONNULL_END
