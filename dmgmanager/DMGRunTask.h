//
//  DMGRunTask.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface DMGRunTaskResult : NSObject
@property (nonatomic, assign, readonly) int terminationStatus;
@property (nonatomic, copy, readonly) NSData *standardOutput;
@property (nonatomic, copy, readonly) NSData *standardError;
@property (nonatomic, strong, nullable, readonly) NSError *launchError;
@property (nonatomic, assign, readonly, getter=isLaunchSuccessful) BOOL launchSuccessful;
@end

@interface DMGRunTask : NSObject

@property (nonatomic, strong, nullable, readonly) NSTask *runningTask;

- (DMGRunTaskResult *)runExecutableAtPath:(NSString *)executablePath
                                arguments:(NSArray<NSString *> *)arguments
                               stdinString:(nullable NSString *)stdinString;

- (void)cancel;

@end

NS_ASSUME_NONNULL_END
