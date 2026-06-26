//
//  DMGManagerProtocol.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>
#import "DMGTypes.h"

@class DMGInfo;
@protocol DMGManagerDelegate;

NS_ASSUME_NONNULL_BEGIN

/// DMGManager 对外暴露的纯接口 protocol
/// 业务层只依赖此 protocol，不感知实现细节
@protocol DMGManagerProtocol <NSObject>

/// 委托
@property (nonatomic, weak, nullable) id<DMGManagerDelegate> delegate;

/// 所有回调派发到此队列（默认 main queue）
@property (nonatomic, strong, nullable) dispatch_queue_t completionQueue;

/// 当前已挂载的磁盘列表（key = imagePath）
@property (nonatomic, copy, readonly) NSDictionary<NSString *, DMGInfo *> *attachedDisks;

// MARK: - 创建

/// 创建磁盘映像（DMG / sparsebundle / sparseimage）
/// @param destinationPath 目标路径（含扩展名）
/// @param sizeBytes 镜像大小（字节）
/// @param volumeName 卷标名称
/// @param filesystem 文件系统
/// @param diskType 镜像类型
/// @param encryption 加密算法（nil 表示不加密）
/// @param password 加密密码
/// @param completion 完成回调，info 为创建后的文件属性
- (void)createImageAtPath:(NSString *)destinationPath
                sizeBytes:(uint64_t)sizeBytes
               volumeName:(NSString *)volumeName
               filesystem:(DMGFilesystem)filesystem
                 diskType:(DMGDiskType)diskType
               encryption:(nullable DMGEncryption)encryption
                 password:(nullable NSString *)password
               completion:(void (^)(DMGInfo *_Nullable info, NSError *_Nullable error))completion;

// MARK: - 挂载

/// 按指定选项挂载磁盘映像
/// @param imagePath 镜像路径
/// @param password 加密密码（nil 表示不提供）
/// @param noBrowse 是否不在 Finder 显示
/// @param readonly 是否只读挂载
/// @param noVerify 是否跳过校验
/// @param noAutoFsck 是否跳过自动文件系统检查
/// @param mountPoint 指定挂载点路径（nil 表示使用系统默认）
/// @param completion 完成回调
- (void)attachImageAtPath:(NSString *)imagePath
                 password:(nullable NSString *)password
                 noBrowse:(BOOL)noBrowse
                 readonly:(BOOL)readonly
                 noVerify:(BOOL)noVerify
               noAutoFsck:(BOOL)noAutoFsck
                mountPoint:(nullable NSString *)mountPoint
               completion:(void (^)(DMGInfo *_Nullable info, NSError *_Nullable error))completion;

// MARK: - 卸载

/// 卸载磁盘
/// @param bsdName 设备节点名（如 "disk5"）或挂载路径（如 "/Volumes/MyDisk"）
/// @param force 是否强制卸载（文件被占用时尝试 force）
/// @param completion 完成回调
- (void)detachDiskWithBSDName:(NSString *)bsdName
                        force:(BOOL)force
                   completion:(void (^)(NSError *_Nullable error))completion;

// MARK: - 删除

/// 删除磁盘映像（先卸载再删除）
/// @param imagePath 镜像路径
/// @param completion 完成回调
- (void)deleteImageAtPath:(NSString *)imagePath
               completion:(void (^)(NSError *_Nullable error))completion;

// MARK: - 查询

/// 查询磁盘是否已挂载
- (BOOL)isDiskAttachedAtPath:(NSString *)imagePath;

/// 根据镜像路径获取挂载信息
- (nullable DMGInfo *)infoForImageAtPath:(NSString *)imagePath;

@end

NS_ASSUME_NONNULL_END
