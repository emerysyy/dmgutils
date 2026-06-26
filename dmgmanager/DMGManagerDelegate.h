//
//  DMGManagerDelegate.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>

@class DMGInfo;
@class DMGManager;

NS_ASSUME_NONNULL_BEGIN

@protocol DMGManagerDelegate <NSObject>

@optional

/// 磁盘已成功挂载
/// @param manager 发送方
/// @param info 挂载后的磁盘信息
- (void)dmgManager:(DMGManager *)manager didAttachDisk:(DMGInfo *)info;

/// 磁盘已成功卸载
/// @param manager 发送方
/// @param info 卸载前的磁盘信息
/// @param forced 是否使用了强制卸载
- (void)dmgManager:(nullable DMGManager *)manager didDetachDisk:(DMGInfo *)info forced:(BOOL)forced;

/// 操作失败
/// @param manager 发送方
/// @param error 错误信息
/// @param imagePath 操作的镜像路径（可能 nil）
- (void)dmgManager:(nullable DMGManager *)manager didFailWithError:(NSError *)error
         imagePath:(nullable NSString *)imagePath;

/// 挂载进度（0.0 ~ 1.0）
- (void)dmgManager:(nullable DMGManager *)manager attachProgress:(double)progress
         imagePath:(NSString *)imagePath;

/// 创建进度（0.0 ~ 1.0）
- (void)dmgManager:(nullable DMGManager *)manager createProgress:(double)progress
         imagePath:(NSString *)imagePath;

/// 磁盘从系统中消失（被拔出或卸载）
- (void)dmgManager:(nullable DMGManager *)manager diskDisappeared:(DMGInfo *)info;

/// 新磁盘出现
- (void)dmgManager:(nullable DMGManager *)manager diskAppeared:(DMGInfo *)info;

@end

NS_ASSUME_NONNULL_END
