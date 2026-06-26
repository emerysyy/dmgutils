//
//  DMGManager.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>
#import "DMGManagerProtocol.h"

NS_ASSUME_NONNULL_BEGIN

/// DMGManager 状态
typedef NS_ENUM(NSUInteger, DMGManagerState) {
    DMGManagerStateIdle       = 0,
    DMGManagerStateCreating   = 1,
    DMGManagerStateAttaching  = 2,
    DMGManagerStateDetaching  = 3,
};

/// DMGManager 主类 —— 协调创建、挂载、卸载、事件监听
/// 线程安全，所有状态变更在内部串行队列上执行
@interface DMGManager : NSObject <DMGManagerProtocol>

/// 当前状态
@property (nonatomic, assign, readonly) DMGManagerState state;

/// 快速创建共享实例
@property (class, strong, readonly) DMGManager *sharedManager;

/// 指定初始化
- (instancetype)init NS_DESIGNATED_INITIALIZER;

@end

NS_ASSUME_NONNULL_END
