//
//  DMGCreateEngine.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>
#import "DMGTypes.h"

@class DMGInfo;

NS_ASSUME_NONNULL_BEGIN

/// 封装 `hdiutil create / convert / compact / verify` 的创建引擎
@interface DMGCreateEngine : NSObject

/// 创建磁盘映像
/// @param destinationPath 目标路径（含扩展名）
/// @param sizeBytes 镜像大小（字节）
/// @param volumeName 卷标名称
/// @param filesystem 文件系统
/// @param diskType 镜像类型
/// @param encryption 加密算法（nil 表示不加密）
/// @param password 加密密码
/// @param completion 完成回调，info 为创建后的文件属性，error 为失败原因
- (void)createImageAtPath:(NSString *)destinationPath
                sizeBytes:(uint64_t)sizeBytes
               volumeName:(NSString *)volumeName
               filesystem:(DMGFilesystem)filesystem
                 diskType:(DMGDiskType)diskType
               encryption:(nullable DMGEncryption)encryption
                 password:(nullable NSString *)password
               completion:(void (^)(DMGInfo *_Nullable info, NSError *_Nullable error))completion;

/// 取消当前创建操作
- (void)cancel;

@end

NS_ASSUME_NONNULL_END
