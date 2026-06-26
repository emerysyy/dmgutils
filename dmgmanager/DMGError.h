//
//  DMGError.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// DMGManager 错误域
extern NSErrorDomain const DMGErrorDomain;

/// DMGManager 错误码
typedef NS_ERROR_ENUM(DMGErrorDomain, DMGErrorCode){
    /// hdiutil 进程退出码非零
    DMGErrorHDIUtilFailed          = -1001,
    /// hdiutil attach 返回的 plist 中找不到 system-entities
    DMGErrorMissingSystemEntities  = -1002,
    /// plist 解析失败（格式错误）
    DMGErrorPlistParseFailed       = -1003,
    /// attach 后无法创建 DADiskRef
    DMGErrorDADiskCreateFailed     = -1004,
    /// DADiskMount 被拒绝
    DMGErrorDAMountDissented       = -1005,
    /// DADiskUnmount 被拒绝
    DMGErrorDAUnmountDissented     = -1006,
    /// 指定的镜像文件不存在
    DMGErrorImageNotFound          = -1007,
    /// 镜像已挂载
    DMGErrorAlreadyMounted         = -1008,
    /// 镜像未挂载
    DMGErrorNotMounted             = -1009,
    /// 无权限操作
    DMGErrorPermissionDenied       = -1010,
    /// 正在执行另一操作，状态机冲突
    DMGErrorBusy                   = -1011,
    /// 密码验证失败
    DMGErrorAuthenticationFailed   = -1012,
    /// 超时
    DMGErrorTimeout                = -1013,
    /// 未知错误
    DMGErrorUnknown                = -1999,
};

/// 创建 DMGError 的便捷方法
@interface NSError (DMGError)

/// 根据 hdiutil 退出码创建错误
+ (instancetype)dmg_errorWithHDIUtilExitCode:(int)exitCode
                                    taskError:(nullable NSError *)taskError;

/// 根据 DADissenterRef 状态码创建错误
+ (instancetype)dmg_errorWithDissenterStatus:(OSStatus)status
                                    operation:(NSString *)operation;

/// 通用 DMGError
+ (instancetype)dmg_errorWithCode:(DMGErrorCode)code
                        userInfo:(nullable NSDictionary *)userInfo;

/// 含底层错误的 DMGError
+ (instancetype)dmg_errorWithCode:(DMGErrorCode)code
                     underlyingError:(nullable NSError *)underlying
                            message:(nullable NSString *)message;

@end

NS_ASSUME_NONNULL_END
