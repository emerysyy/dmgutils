# dmgutils

macOS 磁盘镜像（DMG）管理库，提供创建、挂载、卸载、删除和监听磁盘镜像的高级 Objective-C API。

封装了 `hdiutil` 命令行工具和 `DiskArbitration` 框架，支持 APFS、HFS+、exFAT 等文件系统，以及 UDIF、SparseBundle、SparseImage 等多种镜像格式。

## 项目结构

```
dmgutils/
├── dmgutils/              # 主程序入口（使用示例）
│   └── main.m
├── dmgmanager/            # 核心库源码
│   ├── DMGManager.h/mm          # 主协调器（单例、状态机、串行队列）
│   ├── DMGManagerProtocol.h     # 公开 API 协议
│   ├── DMGManagerDelegate.h     # 异步回调代理协议
│   ├── DMGTypes.h/mm            # 类型定义、枚举、字符串常量
│   ├── DMGError.h/mm            # 错误域、错误码、工厂方法
│   ├── DMGInfo.h/mm             # 磁盘镜像状态信息模型
│   ├── DMGEventMonitor.h/mm     # DiskArbitration 事件监听引擎
│   ├── DMGRunTask.h/mm          # NSTask 封装（执行 hdiutil）
│   ├── DMGAttachEngine.h/mm     # 挂载/卸载引擎（hdiutil + DA）
│   └── DMGCreateEngine.h/mm     # 创建引擎（hdiutil create/convert）
└── dmgutils.xcodeproj/    # Xcode 项目文件
```

## 架构概览

```
DMGManagerProtocol  ◄── DMGManager（单例、状态机）
       │                      │
       │          ┌───────────┼───────────┐
       │          │           │           │
       ▼          ▼           ▼           ▼
 DMGManagerDelegate  DMGCreateEngine  DMGAttachEngine  DMGEventMonitor
 （异步回调）              │               │               │
                          │               │               │
                          ▼               ▼               ▼
                      DMGRunTask      DMGRunTask     DiskArbitration
                      (hdiutil)    (hdiutil + DA)    (DARegister*)
                          │               │
                          ▼               ▼
                      DMGError         DMGInfo
                   (NSError 分类)    (数据模型)
                          │
                          ▼
                      DMGTypes
                (枚举、宏、字符串常量)
```

- **DMGManager** 是门面类，持有引擎和事件监听器，管理状态转换，在内部串行队列上序列化所有操作。
- **DMGManagerProtocol** 是业务层依赖的纯接口。
- **DMGManagerDelegate** 提供推送式异步通知（进度、成功、失败、磁盘事件）。
- 所有 completion 回调都通过 `completionQueue`（可配置，默认主队列）分发。

## 快速开始

```objc
#import "DMGManager.h"

// 获取单例
DMGManager *mgr = [DMGManager sharedManager];

// 创建 100MB 加密 DMG
[mgr createImageAtPath:@"/path/to/image.dmg"
             sizeBytes:DMGSizeMB(100)
            volumeName:@"MyDisk"
            filesystem:DMGFilesystemAPFS
              diskType:DMGDiskTypeUDIF
            encryption:DMGEncryptionAES256
              password:@"my-secret"
            completion:^(DMGInfo *info, NSError *error) {
    if (error) return;
    // 创建成功，可以挂载了
}];

// 挂载镜像
[mgr attachImageAtPath:@"/path/to/image.dmg"
              password:@"my-secret"
              noBrowse:NO
              readonly:NO
              noVerify:NO
            noAutoFsck:NO
            mountPoint:nil
            completion:^(DMGInfo *info, NSError *error) {
    if (error) return;
    NSLog(@"挂载成功: %@", info.mountPath);
}];

// 卸载
[mgr detachDiskWithBSDName:@"disk5"
                     force:NO
                completion:^(NSError *error) {
    if (!error) NSLog(@"卸载成功");
}];

// 删除（自动先卸载）
[mgr deleteImageAtPath:@"/path/to/image.dmg" completion:^(NSError *error) {
    if (!error) NSLog(@"删除成功");
}];
```

## API 参考

### DMGManager

主协调器，单例模式。所有操作通过 completion block 异步回调。

#### 状态 `DMGManagerState`

| 值 | 状态 | 说明 |
|----|------|------|
| `0` | `Idle` | 空闲 |
| `1` | `Creating` | 正在创建镜像 |
| `2` | `Attaching` | 正在挂载镜像 |
| `3` | `Detaching` | 正在卸载镜像 |

#### 属性

| 属性 | 类型 | 说明 |
|------|------|------|
| `sharedManager` | class property | 单例 |
| `state` | readonly | 当前状态 |
| `delegate` | weak | 异步事件代理 |
| `completionQueue` | dispatch_queue_t | 回调队列，默认主队列 |
| `attachedDisks` | NSDictionary | 当前已挂载磁盘（key: imagePath） |

#### 方法

| 方法 | 说明 |
|------|------|
| `createImageAtPath:sizeBytes:volumeName:filesystem:diskType:encryption:password:completion:` | 创建磁盘镜像 |
| `attachImageAtPath:password:noBrowse:readonly:noVerify:noAutoFsck:mountPoint:completion:` | 挂载磁盘镜像 |
| `detachDiskWithBSDName:force:completion:` | 卸载磁盘 |
| `deleteImageAtPath:completion:` | 删除镜像（自动先卸载） |
| `isDiskAttachedAtPath:` | 查询是否已挂载 |
| `infoForImageAtPath:` | 获取已挂载镜像的信息 |

### DMGManagerDelegate

所有方法均为 `@optional`：

| 方法 | 触发时机 |
|------|----------|
| `dmgManager:didAttachDisk:` | 镜像挂载成功 |
| `dmgManager:didDetachDisk:forced:` | 镜像卸载成功 |
| `dmgManager:didFailWithError:imagePath:` | 操作失败 |
| `dmgManager:attachProgress:imagePath:` | 挂载进度 (0.0–1.0) |
| `dmgManager:createProgress:imagePath:` | 创建进度 (0.0–1.0) |
| `dmgManager:diskAppeared:` | 系统有新磁盘出现 |
| `dmgManager:diskDisappeared:` | 系统有磁盘消失 |

### DMGInfo

磁盘镜像状态信息模型，遵循 `NSCopying`。

| 属性 | 类型 | 说明 |
|------|------|------|
| `imagePath` | `NSString` | 镜像文件路径 |
| `bsdName` | `NSString?` | BSD 设备名（如 "disk5"） |
| `bsdDevice` | `NSString?` | 设备路径（如 "/dev/disk5"） |
| `mountPath` | `NSString?` | 挂载点（如 "/Volumes/MyDisk"） |
| `volumeKind` | `NSString?` | 卷类型 content-hint |
| `isEncrypted` | `BOOL` | 是否加密 |
| `sizeBytes` | `uint64_t` | 镜像大小（字节） |
| `summary` | 方法 | 返回人类可读的摘要 |

### DMGTypes

#### 尺寸宏

```objc
DMGSizeKB(value)  // value * 1024
DMGSizeMB(value)  // value * 1024^2
DMGSizeGB(value)  // value * 1024^3
DMGSizeTB(value)  // value * 1024^4
```

#### 尺寸格式化函数

| 函数 | 示例 | 说明 |
|------|------|------|
| `DMGSizeString(uint64_t)` | `"1g"`, `"512m"` | hdiutil -size 参数格式 |
| `DMGDisplaySizeString(uint64_t)` | `"1 GB"`, `"512 MB"` | 面向用户展示格式 |

#### 文件系统类型 `DMGFilesystem`

| 常量 | 值 |
|------|----|
| `DMGFilesystemAPFS` | `"APFS"` |
| `DMGFilesystemHFSPlus` | `"HFS+"` |
| `DMGFilesystemHFSPlusJournaled` | `"JHFS+"` |
| `DMGFilesystemExFAT` | `"exFAT"` |
| `DMGFilesystemMSDOS` | `"MS-DOS"` |

#### 镜像类型 `DMGDiskType`

| 常量 | 说明 |
|------|------|
| `DMGDiskTypeSparseBundle` | 可增长的稀疏包 |
| `DMGDiskTypeSparseImage` | 可增长的稀疏镜像 |
| `DMGDiskTypeUDIF` | 通用磁盘镜像（读写） |
| `DMGDiskTypeUDRO` | 只读 UDIF |

#### 加密类型 `DMGEncryption`

| 常量 | 值 |
|------|----|
| `DMGEncryptionAES128` | `"AES-128"` |
| `DMGEncryptionAES256` | `"AES-256"` |

### DMGError

所有错误使用 `DMGErrorDomain` 域。

#### 错误码 `DMGErrorCode`

| 码值 | 常量 | 说明 |
|------|------|------|
| `-1001` | `DMGErrorHDIUtilFailed` | hdiutil 进程非零退出 |
| `-1002` | `DMGErrorMissingSystemEntities` | plist 中缺少 system-entities |
| `-1003` | `DMGErrorPlistParseFailed` | plist 解析失败 |
| `-1004` | `DMGErrorDADiskCreateFailed` | 无法创建 DADiskRef |
| `-1005` | `DMGErrorDAMountDissented` | DADiskMount 被拒绝 |
| `-1006` | `DMGErrorDAUnmountDissented` | DADiskUnmount 被拒绝 |
| `-1007` | `DMGErrorImageNotFound` | 镜像文件不存在 |
| `-1008` | `DMGErrorAlreadyMounted` | 镜像已挂载 |
| `-1009` | `DMGErrorNotMounted` | 镜像未挂载 |
| `-1010` | `DMGErrorPermissionDenied` | 权限被拒绝 |
| `-1011` | `DMGErrorBusy` | 状态机冲突（另一操作进行中） |
| `-1012` | `DMGErrorAuthenticationFailed` | 密码错误 |
| `-1013` | `DMGErrorTimeout` | 操作超时 |
| `-1999` | `DMGErrorUnknown` | 未知错误 |

#### NSError+DMGError 工厂方法

```objc
+ [NSError dmg_errorWithHDIUtilExitCode:taskError:]
+ [NSError dmg_errorWithDissenterStatus:operation:]
+ [NSError dmg_errorWithCode:userInfo:]
+ [NSError dmg_errorWithCode:underlyingError:message:]
```

#### 典型错误处理

```objc
[mgr attachImageAtPath:path ... completion:^(DMGInfo *info, NSError *error) {
    if (error) {
        switch (error.code) {
            case DMGErrorImageNotFound:
                // 文件不存在
                break;
            case DMGErrorAuthenticationFailed:
                // 密码错误
                break;
            case DMGErrorAlreadyMounted:
                // 已挂载，可直接使用
                break;
            case DMGErrorBusy:
                // 正在执行其他操作，稍后重试
                break;
            default:
                break;
        }
    }
    // 使用 info
}];
```

### DMGAttachEngine

底层挂载/卸载引擎，直接使用不需要通过 DMGManager。

```objc
DMGAttachEngine *engine = [[DMGAttachEngine alloc] init];

// 挂载，支持全部参数
[engine attachImageAtPath:@"/path/to/image.dmg"
                password:nil
                noBrowse:YES      // 不在 Finder 显示
                readonly:YES      // 只读挂载
                noVerify:YES      // 跳过校验（更快）
              noAutoFsck:YES      // 跳过文件系统检查
              mountPoint:@"/Volumes/MyMount"
              completion:^(DMGInfo *info, NSError *error) { }];

// 卸载
[engine detachBSDName:@"disk5"
                force:NO
           targetPath:@"/Volumes/MyMount"
           completion:^(NSError *error, BOOL usedForce) {
    // usedForce 表示是否实际使用了强制卸载
}];

// 强制卸载（文件被占用时）
[engine detachBSDName:@"disk5"
                force:YES
           targetPath:@"/Volumes/MyMount"
           completion:^(NSError *error, BOOL usedForce) { }];

// 取消当前操作
[engine cancel];
```

### DMGCreateEngine

底层创建引擎。

```objc
DMGCreateEngine *engine = [[DMGCreateEngine alloc] init];

// 创建加密 DMG
[engine createImageAtPath:@"/path/to/image.dmg"
                sizeBytes:DMGSizeMB(100)
               volumeName:@"MyDisk"
               filesystem:DMGFilesystemAPFS
                 diskType:DMGDiskTypeUDIF
               encryption:DMGEncryptionAES256
                 password:@"my-secret"
               completion:^(DMGInfo *info, NSError *error) { }];

// 创建可增长的 SparseBundle
[engine createImageAtPath:@"/path/to/image.sparsebundle"
                sizeBytes:DMGSizeGB(10)
               volumeName:@"MySparseBundle"
               filesystem:DMGFilesystemAPFS
                 diskType:DMGDiskTypeSparseBundle
               encryption:DMGEncryptionAES128
                 password:nil
               completion:^(DMGInfo *info, NSError *error) { }];

// 取消
[engine cancel];
```

### DMGEventMonitor

监听系统级磁盘事件。

```objc
DMGEventMonitor *monitor = [[DMGEventMonitor alloc] init];
monitor.delegate = mgr; // 委托给 DMGManager

// 开始监听
[monitor startMonitoringWithCompletionQueue:dispatch_get_main_queue()];
NSLog(@"isMonitoring: %d", monitor.isMonitoring);

// 停止监听
[monitor stopMonitoring];
```

### DMGRunTask

底层 `NSTask` 封装，用于执行 `hdiutil` 命令。返回 `DMGRunTaskResult` 包含 `terminationStatus`、`standardOutput`、`standardError`、`launchError`。

```objc
DMGRunTask *task = [[DMGRunTask alloc] init];

// 执行命令
DMGRunTaskResult *result = [task runExecutableAtPath:@"/usr/bin/hdiutil"
                                           arguments:@[@"info", @"-plist"]
                                         stdinString:nil];

if (result.launchSuccessful && result.terminationStatus == 0) {
    NSLog(@"%@", result.standardOutput);
}

// 通过 stdin 传入数据
DMGRunTaskResult *result2 = [task runExecutableAtPath:@"/path/to/tool"
                                            arguments:@[]
                                          stdinString:@"input data"];

// 获取当前运行的任务
NSTask *currentTask = task.runningTask;
if (currentTask) {
    // 取消
    [task cancel];
}
```

## 注意事项

1. **死锁警告**：`DMGManager` 默认 `completionQueue` 为主队列。如果在主线程使用同步等待（如 `dispatch_semaphore_wait`），会导致死锁。使用非主线程同步时，请将 `completionQueue` 设置为后台队列。

2. **串行执行**：`DMGManager` 在内部串行队列上执行操作，同一时间只能执行一个操作（创建/挂载/卸载）。状态机保证不会同时执行冲突操作。

3. **权限**：创建加密镜像和部分 `hdiutil` 操作可能需要管理员权限。

## 运行示例

打开 Xcode 项目并运行 `dmgutils` target，将执行 `main.m` 中全部 API 使用示例：

```bash
open dmgutils.xcodeproj
# Cmd+R 运行
```

## 许可

[MIT]
