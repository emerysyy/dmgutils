//
//  DMGCreateEngine.mm
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import "DMGCreateEngine.h"
#import "DMGInfo.h"
#import "DMGError.h"
#import "DMGRunTask.h"

NS_ASSUME_NONNULL_BEGIN

@interface DMGCreateEngine ()
@property (nonatomic, strong) DMGRunTask *runTask;
@property (nonatomic, strong) dispatch_queue_t queue;
@end

@implementation DMGCreateEngine

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = dispatch_queue_create("com.diskmanager.create-engine", DISPATCH_QUEUE_SERIAL);
        _runTask = [[DMGRunTask alloc] init];
    }
    return self;
}

- (void)createImageAtPath:(NSString *)destinationPath
                sizeBytes:(uint64_t)sizeBytes
               volumeName:(NSString *)volumeName
               filesystem:(DMGFilesystem)filesystem
                 diskType:(DMGDiskType)diskType
               encryption:(nullable DMGEncryption)encryption
                 password:(nullable NSString *)password
               completion:(void (^)(DMGInfo *_Nullable, NSError *_Nullable))completion {
    dispatch_async(_queue, ^{
        [self performCreateAtPath:destinationPath
                         sizeBytes:sizeBytes
                        volumeName:volumeName
                        filesystem:filesystem
                          diskType:diskType
                        encryption:encryption
                          password:password
                        completion:^(DMGInfo *info, NSError *error) {
            if (completion) {
                completion(info, error);
            }
        }];
    });
}

- (void)cancel {
    dispatch_async(_queue, ^{
        [self.runTask cancel];
    });
}

#pragma mark - Private

- (void)performCreateAtPath:(NSString *)path
                  sizeBytes:(uint64_t)sizeBytes
                 volumeName:(NSString *)volumeName
                 filesystem:(DMGFilesystem)filesystem
                   diskType:(DMGDiskType)diskType
                 encryption:(nullable DMGEncryption)encryption
                   password:(nullable NSString *)password
                 completion:(void (^)(DMGInfo *_Nullable, NSError *_Nullable))completion {
    NSError *validationError = [self validationErrorForPath:path sizeBytes:sizeBytes];
    if (validationError) {
        completion(nil, validationError);
        return;
    }

    NSMutableArray *args = [NSMutableArray array];
    [args addObject:@"create"];

    // --- 大小 ---
    NSString *sizeStr = DMGSizeString(sizeBytes);
    [args addObject:@"-size"];
    [args addObject:sizeStr];

    // --- 文件系统 ---
    if (filesystem.length > 0) {
        [args addObject:@"-fs"];
        [args addObject:filesystem];
    }

    // --- 卷标 ---
    if (volumeName.length > 0) {
        [args addObject:@"-volname"];
        [args addObject:volumeName];
    }

    // --- 类型 ---
    if (diskType.length > 0) {
        [args addObject:@"-type"];
        [args addObject:diskType];
    }

    // --- 加密 ---
    if (encryption.length > 0 && password.length > 0) {
        [args addObject:@"-encryption"];
        [args addObject:encryption];
        [args addObject:@"-stdinpass"];
    } else if (encryption.length > 0) {
        [args addObject:@"-encryption"];
        [args addObject:encryption];
    }

    [args addObject:path];

    NSString *stdinString = (encryption.length > 0 && password.length > 0) ? password : nil;
    DMGRunTaskResult *taskResult = [self.runTask runExecutableAtPath:@"/usr/bin/hdiutil"
                                                            arguments:args
                                                           stdinString:stdinString];

    if (!taskResult.isLaunchSuccessful) {
        completion(nil, [NSError dmg_errorWithCode:DMGErrorHDIUtilFailed
                                   underlyingError:taskResult.launchError
                                           message:@"Failed to launch hdiutil create"]);
        return;
    }

    if (taskResult.terminationStatus != 0) {
        NSString *stderrStr = [[NSString alloc] initWithData:taskResult.standardError
                                                    encoding:NSUTF8StringEncoding];
        NSError *err = [NSError dmg_errorWithHDIUtilExitCode:taskResult.terminationStatus taskError:nil];
        NSMutableDictionary *info = [err.userInfo mutableCopy] ?: [NSMutableDictionary dictionary];
        if (stderrStr.length > 0) {
            info[@"hdiutil_stderr"] = stderrStr;
        }
        completion(nil, [NSError errorWithDomain:err.domain code:err.code userInfo:info]);
        return;
    }

    DMGInfo *result = [[DMGInfo alloc] init];
    result.imagePath = path;
    result.sizeBytes = sizeBytes;
    result.isEncrypted = (encryption.length > 0);

    NSFileManager *fm = [NSFileManager defaultManager];
    NSError *attrError = nil;
    NSDictionary *attrs = [fm attributesOfItemAtPath:path error:&attrError];
    if (attrs) {
        result.sizeBytes = [attrs fileSize];
    }

    completion(result, nil);
}

- (NSError *)validationErrorForPath:(NSString *)path sizeBytes:(uint64_t)sizeBytes {
    NSString *trimmedPath = [path stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (trimmedPath.length == 0) {
        return [NSError dmg_errorWithCode:DMGErrorImageNotFound
                                 userInfo:@{NSLocalizedDescriptionKey: @"Destination path is empty"}];
    }

    if (sizeBytes == 0) {
        return [NSError dmg_errorWithCode:DMGErrorUnknown
                                 userInfo:@{NSLocalizedDescriptionKey: @"Image size must be greater than zero"}];
    }

    NSString *parentPath = path.stringByDeletingLastPathComponent;
    BOOL isDirectory = NO;
    if (parentPath.length > 0 &&
        ![[NSFileManager defaultManager] fileExistsAtPath:parentPath isDirectory:&isDirectory]) {
        return [NSError dmg_errorWithCode:DMGErrorImageNotFound
                                 userInfo:@{NSLocalizedDescriptionKey:
                                                [NSString stringWithFormat:@"Destination directory not found at %@", parentPath]}];
    }
    if (parentPath.length > 0 && !isDirectory) {
        return [NSError dmg_errorWithCode:DMGErrorPermissionDenied
                                 userInfo:@{NSLocalizedDescriptionKey:
                                                [NSString stringWithFormat:@"Destination parent is not a directory: %@", parentPath]}];
    }

    if ([[NSFileManager defaultManager] fileExistsAtPath:path]) {
        return [NSError dmg_errorWithCode:DMGErrorAlreadyMounted
                                 userInfo:@{NSLocalizedDescriptionKey:
                                                [NSString stringWithFormat:@"Destination already exists at %@", path]}];
    }

    return nil;
}

@end

NS_ASSUME_NONNULL_END
