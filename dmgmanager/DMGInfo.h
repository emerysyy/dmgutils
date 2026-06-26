//
//  DMGInfo.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 磁盘映像的完整状态信息
@interface DMGInfo : NSObject <NSCopying>

/// 原始镜像文件路径
@property (nonatomic, copy) NSString *imagePath;

/// BSD 设备节点名，如 `disk5`
@property (nonatomic, copy, nullable) NSString *bsdName;

/// 完整设备路径，如 `/dev/disk5`
@property (nonatomic, copy, nullable) NSString *bsdDevice;

/// 挂载点路径，如 `/Volumes/MyDisk`
@property (nonatomic, copy, nullable) NSString *mountPath;

/// 卷类型（hdiutil 返回的 content-hint）
@property (nonatomic, copy, nullable) NSString *volumeKind;

/// 是否已加密
@property (nonatomic, assign) BOOL isEncrypted;

/// 镜像大小（字节）
@property (nonatomic, assign) uint64_t sizeBytes;

/// human-readable 摘要
- (NSString *)summary;

@end

NS_ASSUME_NONNULL_END
