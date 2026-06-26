//
//  main.m
//  dmgutils
//
//  DMGManager 全部 API 使用示例
//

#import <Foundation/Foundation.h>
#import "DMGManager.h"
#import "DMGManagerDelegate.h"
#import "DMGInfo.h"
#import "DMGError.h"
#import "DMGTypes.h"
#import "DMGCreateEngine.h"
#import "DMGAttachEngine.h"
#import "DMGEventMonitor.h"
#import "DMGRunTask.h"

// 辅助：同步等待异步回调
static void WaitBlock(NSTimeInterval timeout, void (^block)(void)) {
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    block();
    dispatch_semaphore_wait(sem,
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(timeout * NSEC_PER_SEC)));
}

// 辅助：带信号的等待
static BOOL Wait(NSTimeInterval timeout, dispatch_semaphore_t sem) {
    return dispatch_semaphore_wait(sem,
        dispatch_time(DISPATCH_TIME_NOW, (int64_t)(timeout * NSEC_PER_SEC))) == 0;
}

// MARK: - DMGTypes 使用示例

/// DMGSize 宏使用示例
static void sampleDMGSizeMacros(void) {
    NSLog(@"\n========== DMGSize 宏 ==========");

    // 计算各种大小的字节数
    uint64_t oneKB  = DMGSizeKB(1);    // 1024
    uint64_t tenMB  = DMGSizeMB(10);   // 10 * 1024 * 1024
    uint64_t twoGB  = DMGSizeGB(2);    // 2 * 1024^3
    uint64_t oneTB  = DMGSizeTB(1);    // 1024^4

    NSLog(@"1 KB  = %llu bytes", oneKB);
    NSLog(@"10 MB = %llu bytes", tenMB);
    NSLog(@"2 GB  = %llu bytes", twoGB);
    NSLog(@"1 TB  = %llu bytes", oneTB);

    // 典型用途: 创建镜像时指定大小
    // [mgr createImageAtPath:@"/tmp/test.dmg"
    //             sizeBytes:DMGSizeMB(100)  // 100 MB
    //            volumeName:@"MyDisk" ...];
}

/// DMGSizeString 使用示例
static void sampleDMGSizeString(void) {
    NSLog(@"\n========== DMGSizeString ==========");

    // 转换为 hdiutil -size 参数格式
    NSLog(@"1024 bytes       → %@", DMGSizeString(1024));               // "1k"
    NSLog(@"1048576 bytes    → %@", DMGSizeString(1048576));            // "1m"
    NSLog(@"1073741824 bytes → %@", DMGSizeString(1073741824));         // "1g"
    NSLog(@"1099511627776    → %@", DMGSizeString(1099511627776ULL));   // "1t"
    NSLog(@"0 bytes          → %@", DMGSizeString(0));                  // "0b"
    NSLog(@"5368709120 bytes → %@", DMGSizeString(5368709120ULL));      // "5g"
}

/// DMGDisplaySizeString 使用示例
static void sampleDMGDisplaySizeString(void) {
    NSLog(@"\n========== DMGDisplaySizeString ==========");

    // 转换为面向用户展示的格式
    NSLog(@"1024 bytes       → %@", DMGDisplaySizeString(1024));                // "1 KB"
    NSLog(@"1048576 bytes    → %@", DMGDisplaySizeString(1048576));             // "1 MB"
    NSLog(@"1073741824 bytes → %@", DMGDisplaySizeString(1073741824));          // "1 GB"
    NSLog(@"512 bytes        → %@", DMGDisplaySizeString(512));                 // "512 bytes"
    NSLog(@"0 bytes          → %@", DMGDisplaySizeString(0));                   // "0 bytes"
    NSLog(@"5 GB             → %@", DMGDisplaySizeString(5ULL * 1024*1024*1024)); // "5 GB"

    // 典型用途: UI 上显示镜像大小
    // sizeLabel.stringValue = DMGDisplaySizeString(info.sizeBytes);
}

/// 文件系统常量使用示例
static void sampleDMGFilesystemConstants(void) {
    NSLog(@"\n========== DMGFilesystem 常量 ==========");

    NSLog(@"APFS               : %@", DMGFilesystemAPFS);
    NSLog(@"HFS+               : %@", DMGFilesystemHFSPlus);
    NSLog(@"HFS+ (Journaled)   : %@", DMGFilesystemHFSPlusJournaled);
    NSLog(@"exFAT              : %@", DMGFilesystemExFAT);
    NSLog(@"MS-DOS (FAT)       : %@", DMGFilesystemMSDOS);

    // 典型用途: 创建镜像时选择文件系统
    // [mgr createImageAtPath:@"/tmp/test.dmg"
    //             sizeBytes:DMGSizeMB(100)
    //            volumeName:@"MyDisk"
    //            filesystem:DMGFilesystemAPFS  // 使用 APFS
    //              diskType:DMGDiskTypeUDIF ...];
}

/// 磁盘类型常量使用示例
static void sampleDMGDiskTypeConstants(void) {
    NSLog(@"\n========== DMGDiskType 常量 ==========");

    NSLog(@"SPARSEBUNDLE : %@", DMGDiskTypeSparseBundle);
    NSLog(@"SPARSEIMAGE  : %@", DMGDiskTypeSparseImage);
    NSLog(@"UDIF (只读)  : %@", DMGDiskTypeUDRO);
    NSLog(@"UDIF (读写)  : %@", DMGDiskTypeUDIF);

    // 典型用途:
    // - 普通 DMG: DMGDiskTypeUDIF
    // - 可增长镜像: DMGDiskTypeSparseBundle 或 DMGDiskTypeSparseImage
    // - 只读发布用: DMGDiskTypeUDRO
}

/// 加密常量使用示例
static void sampleDMGEncryptionConstants(void) {
    NSLog(@"\n========== DMGEncryption 常量 ==========");

    NSLog(@"AES-128 : %@", DMGEncryptionAES128);
    NSLog(@"AES-256 : %@", DMGEncryptionAES256);

    // 典型用途: 创建加密镜像
    // [mgr createImageAtPath:@"/tmp/encrypted.dmg"
    //             sizeBytes:DMGSizeMB(50)
    //            volumeName:@"Secret"
    //            filesystem:DMGFilesystemAPFS
    //              diskType:DMGDiskTypeUDIF
    //            encryption:DMGEncryptionAES256
    //              password:@"mySecret123" ...];
}

// MARK: - DMGError 使用示例

/// 创建 DMGError
static void sampleDMGErrorCreation(void) {
    NSLog(@"\n========== DMGError 创建 ==========");

    // 1. 带 userInfo 创建
    NSError *err1 = [NSError dmg_errorWithCode:DMGErrorImageNotFound
                                      userInfo:@{NSLocalizedDescriptionKey: @"镜像文件 /tmp/test.dmg 不存在"}];
    NSLog(@"err1: domain=%@, code=%ld, desc=%@",
          err1.domain, (long)err1.code, err1.localizedDescription);

    // 2. 带底层错误创建
    NSError *underlying = [NSError errorWithDomain:NSPOSIXErrorDomain
                                              code:ENOENT
                                          userInfo:nil];
    NSError *err2 = [NSError dmg_errorWithCode:DMGErrorHDIUtilFailed
                               underlyingError:underlying
                                       message:@"hdiutil attach 失败"];
    NSLog(@"err2: domain=%@, code=%ld, desc=%@, underlying=%@",
          err2.domain, (long)err2.code, err2.localizedDescription,
          err2.userInfo[NSUnderlyingErrorKey]);

    // 3. 从 hdiutil 退出码创建
    NSError *err3 = [NSError dmg_errorWithHDIUtilExitCode:1 taskError:nil];
    NSLog(@"err3: domain=%@, code=%ld, desc=%@",
          err3.domain, (long)err3.code, err3.localizedDescription);

    // 4. 从 DiskArbitration dissenter 状态码创建
    NSError *err4 = [NSError dmg_errorWithDissenterStatus:2  // kDAReturnBusy
                                                operation:@"DADiskMount"];
    NSLog(@"err4: domain=%@, code=%ld, desc=%@",
          err4.domain, (long)err4.code, err4.localizedDescription);
}

/// 错误处理典型模式
static void sampleDMGErrorHandling(void) {
    NSLog(@"\n========== DMGError 处理模式 ==========");

    // 典型异步回调中的错误处理
    DMGManager *mgr = [DMGManager sharedManager];
    // 使用后台队列避免死锁
    mgr.completionQueue = dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0);

    dispatch_semaphore_t sem = dispatch_semaphore_create(0);

    [mgr attachImageAtPath:@"/nonexistent.dmg"
                  password:nil
                  noBrowse:NO readonly:NO
                  noVerify:NO noAutoFsck:NO
                mountPoint:nil
                completion:^(DMGInfo *info, NSError *error) {
        if (error) {
            // 判断具体错误类型
            switch (error.code) {
                case DMGErrorImageNotFound:
                    NSLog(@"镜像文件未找到");
                    break;
                case DMGErrorAuthenticationFailed:
                    NSLog(@"密码错误");
                    break;
                case DMGErrorAlreadyMounted:
                    NSLog(@"镜像已挂载，无需重复操作");
                    break;
                case DMGErrorBusy:
                    NSLog(@"正在执行其他操作，请稍后重试");
                    break;
                case DMGErrorPermissionDenied:
                    NSLog(@"权限不足，请检查文件权限");
                    break;
                default:
                    NSLog(@"挂载失败: %@", error.localizedDescription);
                    break;
            }
        } else {
            NSLog(@"挂载成功: %@", info.summary);
        }
        dispatch_semaphore_signal(sem);
    }];

    Wait(5.0, sem);
}

// MARK: - DMGInfo 使用示例

/// DMGInfo 创建和使用
static void sampleDMGInfoUsage(void) {
    NSLog(@"\n========== DMGInfo ==========");

    // 创建信息对象
    DMGInfo *info = [[DMGInfo alloc] init];

    // 设置属性（通常由 SDK 填充）
    info.imagePath  = @"/Users/jacky/Downloads/MyApp.dmg";
    info.bsdName    = @"disk5";
    info.bsdDevice  = @"/dev/disk5";
    info.mountPath  = @"/Volumes/MyApp";
    info.volumeKind = @"hfs";
    info.isEncrypted = NO;
    info.sizeBytes  = DMGSizeMB(100);

    // 打印摘要
    NSLog(@"%@", [info summary]);

    // Copy 支持
    DMGInfo *copy = [info copy];
    NSLog(@"copy: %@", [copy summary]);

    // 相等性比较
    DMGInfo *info2 = [[DMGInfo alloc] init];
    info2.imagePath = @"/Users/jacky/Downloads/MyApp.dmg";
    info2.bsdName   = @"disk5";
    NSLog(@"isEqual: %@", [info isEqual:info2] ? @"YES" : @"NO");
}

// MARK: - DMGRunTask 使用示例

/// 执行外部命令
static void sampleDMGRunTaskBasic(void) {
    NSLog(@"\n========== DMGRunTask 基础用法 ==========");

    DMGRunTask *task = [[DMGRunTask alloc] init];

    // 执行命令
    DMGRunTaskResult *result = [task runExecutableAtPath:@"/bin/echo"
                                               arguments:@[@"Hello", @"World"]
                                              stdinString:nil];

    if (result.isLaunchSuccessful && result.terminationStatus == 0) {
        NSString *output = [[NSString alloc] initWithData:result.standardOutput
                                                 encoding:NSUTF8StringEncoding];
        NSLog(@"输出: %@", output);
    } else if (result.launchError) {
        NSLog(@"启动失败: %@", result.launchError);
    } else {
        NSLog(@"命令退出码: %d", result.terminationStatus);
    }
}

/// 带 stdin 输入的命令
static void sampleDMGRunTaskStdin(void) {
    NSLog(@"\n========== DMGRunTask 带 stdin ==========");

    DMGRunTask *task = [[DMGRunTask alloc] init];

    // 通过 stdin 传递数据（例如 /bin/cat 原样输出）
    DMGRunTaskResult *result = [task runExecutableAtPath:@"/bin/cat"
                                               arguments:@[]
                                              stdinString:@"这是通过 stdin 传入的内容"];

    NSString *output = [[NSString alloc] initWithData:result.standardOutput
                                             encoding:NSUTF8StringEncoding];
    NSLog(@"stdout: %@", output);
}

/// 取消正在执行的任务
static void sampleDMGRunTaskCancel(void) {
    NSLog(@"\n========== DMGRunTask 取消 ==========");

    DMGRunTask *task = [[DMGRunTask alloc] init];

    // 在后台执行耗时命令
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        // sleep 10 秒，模拟耗时操作
        DMGRunTaskResult *result = [task runExecutableAtPath:@"/bin/sleep"
                                                   arguments:@[@"10"]
                                                  stdinString:nil];
        if (result.launchError) {
            NSLog(@"命令被取消: %@", result.launchError);
        }
    });

    // 延迟 0.5 秒后取消
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NSLog(@"取消任务...");
        [task cancel];
    });

    // 等待完成
    [NSThread sleepForTimeInterval:1.0];
    NSLog(@"runningTask: %@", task.runningTask ? @"存在" : @"nil");
}

// MARK: - DMGCreateEngine 使用示例

/// 创建磁盘映像
static void sampleDMGCreateEngine(void) {
    NSLog(@"\n========== DMGCreateEngine ==========");

    DMGCreateEngine *engine = [[DMGCreateEngine alloc] init];

    NSString *outputPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"sample.dmg"];

    // 先确保目标不存在
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];

    dispatch_semaphore_t sem = dispatch_semaphore_create(0);

    [engine createImageAtPath:outputPath
                    sizeBytes:DMGSizeMB(10)          // 10 MB
                   volumeName:@"SampleVolume"
                   filesystem:DMGFilesystemAPFS
                     diskType:DMGDiskTypeUDIF
                   encryption:DMGEncryptionAES256     // 可选加密
                     password:@"test123"
                   completion:^(DMGInfo *info, NSError *error) {
        if (error) {
            NSLog(@"创建失败: %@", error.localizedDescription);
        } else {
            NSLog(@"创建成功!");
            NSLog(@"  路径: %@", info.imagePath);
            NSLog(@"  大小: %@", DMGDisplaySizeString(info.sizeBytes));
        }
        dispatch_semaphore_signal(sem);
    }];

    Wait(60.0, sem);

    // 清理
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];
}

/// 创建加密的 sparsebundle
static void sampleDMGCreateSparseBundle(void) {
    NSLog(@"\n========== DMGCreateEngine SparseBundle ==========");

    DMGCreateEngine *engine = [[DMGCreateEngine alloc] init];

    NSString *outputPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"sample.sparsebundle"];
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];

    dispatch_semaphore_t sem = dispatch_semaphore_create(0);

    [engine createImageAtPath:outputPath
                    sizeBytes:DMGSizeMB(50)
                   volumeName:@"Backup"
                   filesystem:DMGFilesystemHFSPlusJournaled   // HFS+ 日志式
                     diskType:DMGDiskTypeSparseBundle          // 可增长格式
                   encryption:DMGEncryptionAES128
                     password:@"backup123"
                   completion:^(DMGInfo *info, NSError *error) {
        if (error) {
            NSLog(@"创建失败: %@", error.localizedDescription);
        } else {
            NSLog(@"SparseBundle 创建成功: %@", info.summary);
            // SparseBundle 适合 Time Machine 备份等场景
        }
        dispatch_semaphore_signal(sem);
    }];

    Wait(60.0, sem);
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];
}

/// 取消创建
static void sampleDMGCreateEngineCancel(void) {
    NSLog(@"\n========== DMGCreateEngine 取消 ==========");

    DMGCreateEngine *engine = [[DMGCreateEngine alloc] init];

    dispatch_semaphore_t sem = dispatch_semaphore_create(0);

    NSString *outputPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"cancel_test.dmg"];
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];

    [engine createImageAtPath:outputPath
                    sizeBytes:DMGSizeGB(10)   // 10 GB - 大文件方便取消
                   volumeName:@"CancelTest"
                   filesystem:DMGFilesystemAPFS
                     diskType:DMGDiskTypeUDIF
                   encryption:nil
                     password:nil
                   completion:^(DMGInfo *info, NSError *error) {
        if (error) {
            NSLog(@"操作被取消或失败: %@", error.localizedDescription);
        }
        dispatch_semaphore_signal(sem);
    }];

    // 稍后取消
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NSLog(@"取消创建...");
        [engine cancel];
    });

    Wait(30.0, sem);
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];
}

// MARK: - DMGAttachEngine 使用示例

/// 挂载磁盘映像
static void sampleDMGAttachEngine(void) {
    NSLog(@"\n========== DMGAttachEngine 挂载 ==========");

    DMGAttachEngine *engine = [[DMGAttachEngine alloc] init];

    // 先创建一个测试用的 dmg
    NSString *dmgPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"attach_test.dmg"];
    [[NSFileManager defaultManager] removeItemAtPath:dmgPath error:nil];

    DMGCreateEngine *createEngine = [[DMGCreateEngine alloc] init];
    dispatch_semaphore_t createSem = dispatch_semaphore_create(0);

    [createEngine createImageAtPath:dmgPath
                          sizeBytes:DMGSizeMB(10)
                         volumeName:@"AttachTest"
                         filesystem:DMGFilesystemAPFS
                           diskType:DMGDiskTypeUDIF
                         encryption:nil
                           password:nil
                         completion:^(DMGInfo *info, NSError *error) {
        dispatch_semaphore_signal(createSem);
    }];
    Wait(60.0, createSem);

    if (![[NSFileManager defaultManager] fileExistsAtPath:dmgPath]) {
        NSLog(@"测试 DMG 创建失败，跳过挂载示例");
        return;
    }

    // 挂载
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);

    [engine attachImageAtPath:dmgPath
                     password:nil
                     noBrowse:NO    // Finder 中可见
                     readonly:NO    // 读写挂载
                     noVerify:NO    // 执行校验
                   noAutoFsck:NO    // 执行文件系统检查
                   mountPoint:nil   // 系统自动选择挂载点
                   completion:^(DMGInfo *info, NSError *error) {
        if (error) {
            NSLog(@"挂载失败: %@", error.localizedDescription);
        } else {
            NSLog(@"挂载成功!");
            NSLog(@"  镜像路径: %@", info.imagePath);
            NSLog(@"  设备节点: %@", info.bsdName);
            NSLog(@"  挂载点:   %@", info.mountPath);
            NSLog(@"  设备路径: %@", info.bsdDevice);
            NSLog(@"  卷类型:   %@", info.volumeKind);

            // 卸载
            dispatch_semaphore_t detachSem = dispatch_semaphore_create(0);
            [engine detachBSDName:info.bsdName
                            force:NO
                       targetPath:info.mountPath
                       completion:^(NSError *detachError, BOOL usedForce) {
                if (detachError) {
                    NSLog(@"卸载失败: %@", detachError.localizedDescription);
                } else {
                    NSLog(@"卸载成功 (force=%d)", usedForce);
                }
                dispatch_semaphore_signal(detachSem);
            }];
            Wait(10.0, detachSem);
        }
        dispatch_semaphore_signal(sem);
    }];

    Wait(30.0, sem);

    // 清理
    [[NSFileManager defaultManager] removeItemAtPath:dmgPath error:nil];
}

/// 只读挂载 + Finder 隐藏
static void sampleDMGAttachReadonlyNoBrowse(void) {
    NSLog(@"\n========== DMGAttachEngine 只读+隐藏 ==========");

    // 创建一个测试 dmg（略，实际使用时需要已有 dmg 文件）
    // 这里演示参数组合

    NSLog(@"示例：只读、不在 Finder 显示、跳过校验");
    NSLog(@"[engine attachImageAtPath:@\"/path/to/image.dmg\"");
    NSLog(@"                  password:nil");
    NSLog(@"                  noBrowse:YES     // 不在 Finder 显示");
    NSLog(@"                  readonly:YES     // 只读挂载");
    NSLog(@"                  noVerify:YES     // 跳过校验（更快）");
    NSLog(@"                noAutoFsck:YES     // 跳过文件系统检查（更快）");
    NSLog(@"                mountPoint:@\"/Volumes/MyMount\"  // 指定挂载点");
    NSLog(@"                completion:^(DMGInfo *info, NSError *error) { ... }];");
}

/// 卸载磁盘（force vs normal）
static void sampleDMGAttachDetach(void) {
    NSLog(@"\n========== DMGAttachEngine 卸载 ==========");

    NSLog(@"// 正常卸载");
    NSLog(@"[engine detachBSDName:@\"disk5\"");
    NSLog(@"                force:NO");
    NSLog(@"           targetPath:@\"/Volumes/MyDisk\"");
    NSLog(@"           completion:^(NSError *error, BOOL usedForce) {");
    NSLog(@"    if (error) {");
    NSLog(@"        // 处理卸载失败");
    NSLog(@"    }");
    NSLog(@"}];");

    NSLog(@"\n// 强制卸载（文件被占用时使用）");
    NSLog(@"[engine detachBSDName:@\"disk5\"");
    NSLog(@"                force:YES");
    NSLog(@"           targetPath:@\"/Volumes/MyDisk\"");
    NSLog(@"           completion:^(NSError *error, BOOL usedForce) {");
    NSLog(@"    // usedForce 表示是否实际使用了强制卸载");
    NSLog(@"}];");
}

// MARK: - DMGEventMonitor 使用示例

/// 事件监听
static void sampleDMGEventMonitor(void) {
    NSLog(@"\n========== DMGEventMonitor ==========");

    DMGEventMonitor *monitor = [[DMGEventMonitor alloc] init];

    // 查询初始状态
    NSLog(@"isMonitoring: %@", monitor.isMonitoring ? @"YES" : @"NO");
    NSLog(@"discoveredDisks count: %lu", (unsigned long)monitor.discoveredDisks.count);

    // 启动监听
    [monitor startMonitoringWithCompletionQueue:dispatch_get_main_queue()];
    [NSThread sleepForTimeInterval:0.2];
    NSLog(@"启动后 isMonitoring: %@", monitor.isMonitoring ? @"YES" : @"NO");

    // 停止监听
    [monitor stopMonitoring];
    [NSThread sleepForTimeInterval:0.1];
    NSLog(@"停止后 isMonitoring: %@", monitor.isMonitoring ? @"YES" : @"NO");
}

// MARK: - DMGManager 使用示例

/// DMGManager 初始化和基本属性
static void sampleDMGManagerBasic(void) {
    NSLog(@"\n========== DMGManager 基本信息 ==========");

    // 获取单例
    DMGManager *mgr = [DMGManager sharedManager];
    NSLog(@"sharedManager: %@", mgr);

    // 状态
    NSLog(@"当前状态: %lu (0=Idle, 1=Creating, 2=Attaching, 3=Detaching)",
          (unsigned long)mgr.state);

    // 已挂载磁盘
    NSLog(@"已挂载磁盘数: %lu", (unsigned long)mgr.attachedDisks.count);
    for (NSString *path in mgr.attachedDisks) {
        DMGInfo *info = mgr.attachedDisks[path];
        NSLog(@"  %@ → %@", path, info.summary);
    }

    // 设置回调队列
    dispatch_queue_t myQueue = dispatch_queue_create("com.example.dmg", DISPATCH_QUEUE_SERIAL);
    mgr.completionQueue = myQueue;
    NSLog(@"completionQueue 已设置为自定义队列");
}

/// DMGManager 创建镜像
static void sampleDMGManagerCreate(void) {
    NSLog(@"\n========== DMGManager 创建镜像 ==========");

    DMGManager *mgr = [[DMGManager alloc] init];
    // !!! 关键：不能使用主队列，否则 Wait() 会死锁
    mgr.completionQueue = dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0);

    NSString *outputPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"mgr_create.dmg"];
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];

    dispatch_semaphore_t sem = dispatch_semaphore_create(0);

    [mgr createImageAtPath:outputPath
                 sizeBytes:DMGSizeMB(20)
                volumeName:@"ManagerDisk"
                filesystem:DMGFilesystemAPFS
                  diskType:DMGDiskTypeUDIF
                encryption:nil
                  password:nil
                completion:^(DMGInfo *info, NSError *error) {
        if (error) {
            NSLog(@"创建失败: %@", error.localizedDescription);
        } else {
            NSLog(@"创建成功: %@", info.summary);
        }
        dispatch_semaphore_signal(sem);
    }];

    Wait(60.0, sem);
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];
}

/// DMGManager 挂载镜像
static void sampleDMGManagerAttach(void) {
    NSLog(@"\n========== DMGManager 挂载镜像 ==========");

    DMGManager *mgr = [[DMGManager alloc] init];
    mgr.completionQueue = dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0);

    // 先创建测试 dmg
    NSString *dmgPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"mgr_attach.dmg"];
    [[NSFileManager defaultManager] removeItemAtPath:dmgPath error:nil];

    dispatch_semaphore_t createSem = dispatch_semaphore_create(0);
    [mgr createImageAtPath:dmgPath sizeBytes:DMGSizeMB(10)
               volumeName:@"AttachDisk" filesystem:DMGFilesystemAPFS
                 diskType:DMGDiskTypeUDIF encryption:nil password:nil
               completion:^(DMGInfo *i, NSError *e) { dispatch_semaphore_signal(createSem); }];
    Wait(60.0, createSem);

    if (![[NSFileManager defaultManager] fileExistsAtPath:dmgPath]) {
        NSLog(@"测试文件创建失败");
        return;
    }

    // 挂载
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    __block NSString *bsdName = nil;

    [mgr attachImageAtPath:dmgPath
                  password:nil
                  noBrowse:NO
                  readonly:NO
                  noVerify:NO
                noAutoFsck:NO
                mountPoint:nil
                completion:^(DMGInfo *info, NSError *error) {
        if (error) {
            NSLog(@"挂载失败: %@", error.localizedDescription);
        } else {
            NSLog(@"挂载成功: %@", info.summary);
            bsdName = info.bsdName;

            // 查询
            BOOL attached = [mgr isDiskAttachedAtPath:dmgPath];
            NSLog(@"isDiskAttachedAtPath: %@", attached ? @"YES" : @"NO");

            DMGInfo *queried = [mgr infoForImageAtPath:dmgPath];
            NSLog(@"infoForImageAtPath: %@", queried ? queried.summary : @"nil");
        }
        dispatch_semaphore_signal(sem);
    }];

    Wait(30.0, sem);

    // 卸载
    if (bsdName) {
        dispatch_semaphore_t detachSem = dispatch_semaphore_create(0);
        [mgr detachDiskWithBSDName:bsdName force:NO completion:^(NSError *error) {
            if (error) {
                NSLog(@"卸载失败: %@", error.localizedDescription);
            } else {
                NSLog(@"卸载成功");

                // 卸载后查询
                BOOL attached = [mgr isDiskAttachedAtPath:dmgPath];
                NSLog(@"卸载后 isDiskAttachedAtPath: %@", attached ? @"YES" : @"NO");
            }
            dispatch_semaphore_signal(detachSem);
        }];
        Wait(10.0, detachSem);
    }

    [[NSFileManager defaultManager] removeItemAtPath:dmgPath error:nil];
}

/// DMGManager 删除镜像（自动先卸载再删除）
static void sampleDMGManagerDelete(void) {
    NSLog(@"\n========== DMGManager 删除镜像 ==========");

    DMGManager *mgr = [[DMGManager alloc] init];
    mgr.completionQueue = dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0);

    // 先创建再挂载再删除
    NSString *dmgPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"mgr_delete.dmg"];
    [[NSFileManager defaultManager] removeItemAtPath:dmgPath error:nil];

    dispatch_semaphore_t createSem = dispatch_semaphore_create(0);
    [mgr createImageAtPath:dmgPath sizeBytes:DMGSizeMB(10)
               volumeName:@"DeleteDisk" filesystem:DMGFilesystemAPFS
                 diskType:DMGDiskTypeUDIF encryption:nil password:nil
               completion:^(DMGInfo *i, NSError *e) { dispatch_semaphore_signal(createSem); }];
    Wait(60.0, createSem);

    if (![[NSFileManager defaultManager] fileExistsAtPath:dmgPath]) {
        NSLog(@"测试文件创建失败");
        return;
    }

    // 挂载
    dispatch_semaphore_t attachSem = dispatch_semaphore_create(0);
    [mgr attachImageAtPath:dmgPath password:nil
                  noBrowse:NO readonly:NO noVerify:NO noAutoFsck:NO
                mountPoint:nil
                completion:^(DMGInfo *info, NSError *error) {
        dispatch_semaphore_signal(attachSem);
    }];
    Wait(30.0, attachSem);

    // 删除（自动先卸载）
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    [mgr deleteImageAtPath:dmgPath completion:^(NSError *error) {
        if (error) {
            NSLog(@"删除失败: %@", error.localizedDescription);
        } else {
            NSLog(@"删除成功（已自动卸载）");

            BOOL exists = [[NSFileManager defaultManager] fileExistsAtPath:dmgPath];
            NSLog(@"文件还存在吗: %@", exists ? @"YES" : @"NO");

            BOOL attached = [mgr isDiskAttachedAtPath:dmgPath];
            NSLog(@"还挂着吗: %@", attached ? @"YES" : @"NO");
        }
        dispatch_semaphore_signal(sem);
    }];

    Wait(30.0, sem);
}

/// DMGManagerDelegate 使用示例
@interface SampleDelegate : NSObject <DMGManagerDelegate>
@end

@implementation SampleDelegate

- (void)dmgManager:(DMGManager *)manager didAttachDisk:(DMGInfo *)info {
    NSLog(@"[Delegate] 磁盘挂载: %@", info.summary);
}

- (void)dmgManager:(DMGManager *)manager didDetachDisk:(DMGInfo *)info forced:(BOOL)forced {
    NSLog(@"[Delegate] 磁盘卸载: %@ (forced=%@)", info.summary, forced ? @"YES" : @"NO");
}

- (void)dmgManager:(DMGManager *)manager didFailWithError:(NSError *)error imagePath:(NSString *)imagePath {
    NSLog(@"[Delegate] 操作失败: %@ path=%@", error.localizedDescription, imagePath);
}

- (void)dmgManager:(DMGManager *)manager attachProgress:(double)progress imagePath:(NSString *)imagePath {
    NSLog(@"[Delegate] 挂载进度: %.0f%% path=%@", progress * 100, imagePath);
}

- (void)dmgManager:(DMGManager *)manager createProgress:(double)progress imagePath:(NSString *)imagePath {
    NSLog(@"[Delegate] 创建进度: %.0f%% path=%@", progress * 100, imagePath);
}

- (void)dmgManager:(DMGManager *)manager diskDisappeared:(DMGInfo *)info {
    NSLog(@"[Delegate] 磁盘消失: %@", info.summary);
}

- (void)dmgManager:(DMGManager *)manager diskAppeared:(DMGInfo *)info {
    NSLog(@"[Delegate] 磁盘出现: %@", info.summary);
}

@end

static void sampleDMGManagerDelegate(void) {
    NSLog(@"\n========== DMGManagerDelegate ==========");

    DMGManager *mgr = [[DMGManager alloc] init];
    mgr.completionQueue = dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0);

    // 设置 delegate 接收事件回调
    SampleDelegate *delegate = [[SampleDelegate alloc] init];
    mgr.delegate = delegate;

    NSLog(@"Delegate 已设置，所有操作将通过 delegate 回调通知");

    // 创建并挂载，观察 delegate 回调
    NSString *dmgPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"mgr_delegate.dmg"];
    [[NSFileManager defaultManager] removeItemAtPath:dmgPath error:nil];

    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    [mgr createImageAtPath:dmgPath sizeBytes:DMGSizeMB(10)
               volumeName:@"DelegateDisk" filesystem:DMGFilesystemAPFS
                 diskType:DMGDiskTypeUDIF encryption:nil password:nil
               completion:^(DMGInfo *info, NSError *error) {
        if (!error) {
            [mgr attachImageAtPath:dmgPath password:nil
                          noBrowse:NO readonly:NO noVerify:NO noAutoFsck:NO
                        mountPoint:nil
                        completion:^(DMGInfo *attachedInfo, NSError *attachError) {
                if (!attachError) {
                    // 等待 delegate 回调
                    [NSThread sleepForTimeInterval:0.2];
                    // 卸载
                    [mgr detachDiskWithBSDName:attachedInfo.bsdName force:NO
                                    completion:^(NSError *e) {
                        [NSThread sleepForTimeInterval:0.2];
                        // 删除
                        [mgr deleteImageAtPath:dmgPath completion:^(NSError *delError) {
                            dispatch_semaphore_signal(sem);
                        }];
                    }];
                } else {
                    dispatch_semaphore_signal(sem);
                }
            }];
        } else {
            dispatch_semaphore_signal(sem);
        }
    }];

    Wait(120.0, sem);
}

// MARK: - main

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSLog(@"\n╔══════════════════════════════════════════════╗");
        NSLog(@"║      DMGManager API 使用示例                 ║");
        NSLog(@"╚══════════════════════════════════════════════╝");

        // ---- DMGTypes ----
        sampleDMGSizeMacros();
        sampleDMGSizeString();
        sampleDMGDisplaySizeString();
        sampleDMGFilesystemConstants();
        sampleDMGDiskTypeConstants();
        sampleDMGEncryptionConstants();

        // ---- DMGError ----
        sampleDMGErrorCreation();
        sampleDMGErrorHandling();

        // ---- DMGInfo ----
        sampleDMGInfoUsage();

        // ---- DMGRunTask ----
        sampleDMGRunTaskBasic();
        sampleDMGRunTaskStdin();
        sampleDMGRunTaskCancel();

        // ---- DMGCreateEngine ----
        sampleDMGCreateEngine();
        sampleDMGCreateSparseBundle();
        sampleDMGCreateEngineCancel();

        // ---- DMGAttachEngine ----
        sampleDMGAttachEngine();
        sampleDMGAttachReadonlyNoBrowse();
        sampleDMGAttachDetach();

        // ---- DMGEventMonitor ----
        sampleDMGEventMonitor();

        // ---- DMGManager ----
        sampleDMGManagerBasic();
        sampleDMGManagerCreate();
        sampleDMGManagerAttach();
        sampleDMGManagerDelete();
        sampleDMGManagerDelegate();

        NSLog(@"\n========== 全部示例执行完毕 ==========\n");
    }
    return 0;
}
