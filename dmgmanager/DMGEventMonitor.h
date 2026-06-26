//
//  DMGEventMonitor.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>
#import <DiskArbitration/DiskArbitration.h>

@class DMGInfo;
@protocol DMGManagerDelegate;

NS_ASSUME_NONNULL_BEGIN

/// 监听磁盘出现/消失事件的引擎
/// 通过 DiskArbitration 注册回调，构造 DMGInfo 通知上层
@interface DMGEventMonitor : NSObject

/// 委托（引用自 DMGManager，不另行持有）
@property (nonatomic, weak, nullable) id<DMGManagerDelegate> delegate;

/// 启动监听
/// @param queue 事件转发队列（默认 main queue）
- (void)startMonitoringWithCompletionQueue:(nullable dispatch_queue_t)queue;

/// 停止监听
- (void)stopMonitoring;

/// 当前是否正在监听
@property (nonatomic, assign, readonly) BOOL isMonitoring;

/// 最近发现的磁盘列表
@property (nonatomic, copy, readonly) NSArray<DMGInfo *> *discoveredDisks;

@end

NS_ASSUME_NONNULL_END
