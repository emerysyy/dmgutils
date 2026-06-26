//
//  DMGAttachEngine.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>
#import <DiskArbitration/DiskArbitration.h>

@class DMGInfo;

NS_ASSUME_NONNULL_BEGIN

/// 封装挂载/卸载操作的引擎
/// 策略：
/// 1. Attach：DMGRunTask + hdiutil attach -plist → 解析设备节点 → DADiskMount 获取挂载路径
/// 2. Detach：DADiskUnmount，失败时 fallback 到 hdiutil detach -force
@interface DMGAttachEngine : NSObject

/// 挂载磁盘映像
/// @param imagePath 镜像路径
/// @param password 加密密码（nil 则弹出 GUI 密码输入框）
/// @param noBrowse 是否不在 Finder 显示
/// @param readonly 是否只读挂载
/// @param noVerify 是否跳过校验
/// @param noAutoFsck 是否跳过自动文件系统检查
/// @param mountPoint 指定挂载点路径
/// @param completion 完成回调
- (void)attachImageAtPath:(NSString *)imagePath
                 password:(nullable NSString *)password
                 noBrowse:(BOOL)noBrowse
                 readonly:(BOOL)readonly
                 noVerify:(BOOL)noVerify
               noAutoFsck:(BOOL)noAutoFsck
                mountPoint:(nullable NSString *)mountPoint
               completion:(void (^)(DMGInfo *_Nullable info, NSError *_Nullable error))completion;

/// 卸载磁盘
/// @param bsdName 设备节点名（如 "disk5"）
/// @param force 是否强制卸载
/// @param targetPath 需要释放占用进程的挂载路径
/// @param completion 完成回调
- (void)detachBSDName:(NSString *)bsdName
                force:(BOOL)force
           targetPath:(nullable NSString *)targetPath
           completion:(void (^)(NSError *_Nullable error, BOOL usedForce))completion;

/// 取消当前 attach 操作
- (void)cancel;

@end

NS_ASSUME_NONNULL_END
