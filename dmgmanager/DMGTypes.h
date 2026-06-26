//
//  DMGTypes.h
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

#define DMGSizeKB(value) ((uint64_t)(value) * 1024ULL)
#define DMGSizeMB(value) (DMGSizeKB(value) * 1024ULL)
#define DMGSizeGB(value) (DMGSizeMB(value) * 1024ULL)
#define DMGSizeTB(value) (DMGSizeGB(value) * 1024ULL)

typedef NSString *DMGFilesystem NS_EXTENSIBLE_STRING_ENUM;
extern DMGFilesystem const DMGFilesystemAPFS;
extern DMGFilesystem const DMGFilesystemHFSPlus;
extern DMGFilesystem const DMGFilesystemHFSPlusJournaled;
extern DMGFilesystem const DMGFilesystemExFAT;
extern DMGFilesystem const DMGFilesystemMSDOS;

typedef NSString *DMGDiskType NS_EXTENSIBLE_STRING_ENUM;
extern DMGDiskType const DMGDiskTypeSparseBundle;
extern DMGDiskType const DMGDiskTypeSparseImage;
extern DMGDiskType const DMGDiskTypeUDIF;
extern DMGDiskType const DMGDiskTypeUDRO;

typedef NSString *DMGEncryption NS_EXTENSIBLE_STRING_ENUM;
extern DMGEncryption const DMGEncryptionAES128;
extern DMGEncryption const DMGEncryptionAES256;

/// 返回 hdiutil `-size` 参数使用的容量字符串，例如 `100g`、`512m`、`4k`。
FOUNDATION_EXPORT NSString *DMGSizeString(uint64_t bytes);

/// 返回面向用户展示的容量字符串，例如 `100 GB`、`512 MB`、`4 KB`。
FOUNDATION_EXPORT NSString *DMGDisplaySizeString(uint64_t bytes);

NS_ASSUME_NONNULL_END
