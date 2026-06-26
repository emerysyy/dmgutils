//
//  DMGRunTask.mm
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import "DMGRunTask.h"

NS_ASSUME_NONNULL_BEGIN

@interface DMGRunTaskResult ()
@property (nonatomic, assign) int terminationStatus;
@property (nonatomic, copy) NSData *standardOutput;
@property (nonatomic, copy) NSData *standardError;
@property (nonatomic, strong, nullable) NSError *launchError;
@end

@implementation DMGRunTaskResult

- (BOOL)isLaunchSuccessful {
    return self.launchError == nil;
}

@end

@interface DMGRunTask ()
@property (nonatomic, strong, nullable) NSTask *runningTask;
@end

@implementation DMGRunTask

- (DMGRunTaskResult *)runExecutableAtPath:(NSString *)executablePath
                                arguments:(NSArray<NSString *> *)arguments
                               stdinString:(nullable NSString *)stdinString {
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:executablePath];
    task.arguments = arguments;
    task.qualityOfService = NSQualityOfServiceUserInitiated;

    NSPipe *outputPipe = [NSPipe pipe];
    NSPipe *errorPipe = [NSPipe pipe];
    task.standardOutput = outputPipe;
    task.standardError = errorPipe;

    if (stdinString.length > 0) {
        NSPipe *inputPipe = [NSPipe pipe];
        task.standardInput = inputPipe;
        NSData *inputData = [[stdinString stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
        [inputPipe.fileHandleForWriting writeData:inputData];
        [inputPipe.fileHandleForWriting closeFile];
    }

    DMGRunTaskResult *result = [[DMGRunTaskResult alloc] init];
    self.runningTask = task;

    NSError *launchError = nil;
    if (![task launchAndReturnError:&launchError]) {
        self.runningTask = nil;
        result.launchError = launchError;
        result.terminationStatus = -1;
        result.standardOutput = [NSData data];
        result.standardError = [NSData data];
        return result;
    }

    NSMutableData *standardOutput = [NSMutableData data];
    NSMutableData *standardError = [NSMutableData data];
    [self collectOutputFromTask:task
                     outputPipe:outputPipe
                      errorPipe:errorPipe
                 standardOutput:standardOutput
                  standardError:standardError];

    self.runningTask = nil;
    result.terminationStatus = task.terminationStatus;
    result.standardOutput = [standardOutput copy];
    result.standardError = [standardError copy];
    return result;
}

- (void)cancel {
    [self.runningTask terminate];
    self.runningTask = nil;
}

- (void)collectOutputFromTask:(NSTask *)task
                   outputPipe:(NSPipe *)outputPipe
                    errorPipe:(NSPipe *)errorPipe
               standardOutput:(NSMutableData *)standardOutput
                standardError:(NSMutableData *)standardError {
    outputPipe.fileHandleForReading.readabilityHandler = ^(NSFileHandle * _Nonnull handle) {
        NSData *data = [handle availableData];
        if (data.length > 0) {
            @synchronized (standardOutput) {
                [standardOutput appendData:data];
            }
        }
    };
    errorPipe.fileHandleForReading.readabilityHandler = ^(NSFileHandle * _Nonnull handle) {
        NSData *data = [handle availableData];
        if (data.length > 0) {
            @synchronized (standardError) {
                [standardError appendData:data];
            }
        }
    };

    [task waitUntilExit];

    outputPipe.fileHandleForReading.readabilityHandler = nil;
    errorPipe.fileHandleForReading.readabilityHandler = nil;

}

@end

NS_ASSUME_NONNULL_END
