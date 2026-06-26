//
//  DMGTypes.mm
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import "DMGTypes.h"

NS_ASSUME_NONNULL_BEGIN

DMGFilesystem const DMGFilesystemAPFS             = @"APFS";
DMGFilesystem const DMGFilesystemHFSPlus          = @"HFS+";
DMGFilesystem const DMGFilesystemHFSPlusJournaled = @"JHFS+";
DMGFilesystem const DMGFilesystemExFAT            = @"exFAT";
DMGFilesystem const DMGFilesystemMSDOS            = @"MS-DOS";

DMGDiskType const DMGDiskTypeSparseBundle = @"SPARSEBUNDLE";
DMGDiskType const DMGDiskTypeSparseImage  = @"SPARSEIMAGE";
DMGDiskType const DMGDiskTypeUDIF         = @"UDIF";
DMGDiskType const DMGDiskTypeUDRO         = @"UDRO";

DMGEncryption const DMGEncryptionAES128 = @"AES-128";
DMGEncryption const DMGEncryptionAES256 = @"AES-256";

NSString *DMGSizeString(uint64_t bytes) {
    if (bytes == 0) {
        return @"0b";
    }
    if (bytes % DMGSizeTB(1) == 0) {
        return [NSString stringWithFormat:@"%llut", (unsigned long long)(bytes / DMGSizeTB(1))];
    }
    if (bytes % DMGSizeGB(1) == 0) {
        return [NSString stringWithFormat:@"%llug", (unsigned long long)(bytes / DMGSizeGB(1))];
    }
    if (bytes % DMGSizeMB(1) == 0) {
        return [NSString stringWithFormat:@"%llum", (unsigned long long)(bytes / DMGSizeMB(1))];
    }
    if (bytes % DMGSizeKB(1) == 0) {
        return [NSString stringWithFormat:@"%lluk", (unsigned long long)(bytes / DMGSizeKB(1))];
    }
    return [NSString stringWithFormat:@"%llub", (unsigned long long)bytes];
}

NSString *DMGDisplaySizeString(uint64_t bytes) {
    double size = 0;
    NSString *unit = @"bytes";

    if (bytes >= DMGSizeTB(1)) {
        size = (double)bytes / DMGSizeTB(1);
        unit = @"TB";
    } else if (bytes >= DMGSizeGB(1)) {
        size = (double)bytes / DMGSizeGB(1);
        unit = @"GB";
    } else if (bytes >= DMGSizeMB(1)) {
        size = (double)bytes / DMGSizeMB(1);
        unit = @"MB";
    } else if (bytes >= DMGSizeKB(1)) {
        size = (double)bytes / DMGSizeKB(1);
        unit = @"KB";
    } else {
        return [NSString stringWithFormat:@"%llu bytes", (unsigned long long)bytes];
    }

    NSString *value = [NSString stringWithFormat:@"%.2f", size];
    while ([value hasSuffix:@"0"]) {
        value = [value substringToIndex:value.length - 1];
    }
    if ([value hasSuffix:@"."]) {
        value = [value substringToIndex:value.length - 1];
    }

    return [NSString stringWithFormat:@"%@ %@", value, unit];
}

NS_ASSUME_NONNULL_END
