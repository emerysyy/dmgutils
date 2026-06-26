//
//  DMGError.m
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import "DMGError.h"
#import <DiskArbitration/DiskArbitration.h>

NS_ASSUME_NONNULL_BEGIN

NSErrorDomain const DMGErrorDomain = @"com.diskmanager.dmg";

@implementation NSError (DMGError)

+ (instancetype)dmg_errorWithHDIUtilExitCode:(int)exitCode
                                   taskError:(nullable NSError *)taskError {
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    info[NSLocalizedDescriptionKey] = [NSString stringWithFormat:@"hdiutil exited with code %d", exitCode];
    if (taskError) {
        info[NSUnderlyingErrorKey] = taskError;
    }
    return [self errorWithDomain:DMGErrorDomain
                            code:DMGErrorHDIUtilFailed
                        userInfo:info];
}

+ (instancetype)dmg_errorWithDissenterStatus:(OSStatus)status
                                   operation:(NSString *)operation {
    NSString *desc = (status == kDAReturnSuccess) ? @"Success" :
                     (status == kDAReturnError)    ? @"General DA error" :
                     (status == kDAReturnBusy)     ? @"Resource busy" :
                     (status == kDAReturnBadArgument) ? @"Bad argument" :
                     (status == kDAReturnExclusiveAccess) ? @"Exclusive access" :
                     (status == kDAReturnNoResources) ? @"No resources" :
                     (status == kDAReturnNotFound)  ? @"Not found" :
                     (status == kDAReturnNotPrivileged) ? @"Not privileged" :
                     [NSString stringWithFormat:@"DA status %d", (int)status];
    DMGErrorCode code = [operation.lowercaseString containsString:@"unmount"] ? DMGErrorDAUnmountDissented : DMGErrorDAMountDissented;
    return [self errorWithDomain:DMGErrorDomain
                            code:code
                        userInfo:@{
                            NSLocalizedDescriptionKey: [NSString stringWithFormat:@"%@: %@", operation, desc],
                            @"DADissenterStatus": @(status),
                        }];
}

+ (instancetype)dmg_errorWithCode:(DMGErrorCode)code
                        userInfo:(nullable NSDictionary *)userInfo {
    return [self errorWithDomain:DMGErrorDomain code:code userInfo:userInfo];
}

+ (instancetype)dmg_errorWithCode:(DMGErrorCode)code
                  underlyingError:(nullable NSError *)underlying
                          message:(nullable NSString *)message {
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    if (message) {
        info[NSLocalizedDescriptionKey] = message;
    }
    if (underlying) {
        info[NSUnderlyingErrorKey] = underlying;
    }
    if (info.count == 0) {
        return [self errorWithDomain:DMGErrorDomain code:code userInfo:nil];
    }
    return [self errorWithDomain:DMGErrorDomain code:code userInfo:info];
}

@end

NS_ASSUME_NONNULL_END
