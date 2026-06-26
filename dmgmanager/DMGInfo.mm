//
//  DMGInfo.m
//  DiskManager
//
//  Created by jacky on 2026/6/26.
//

#import "DMGInfo.h"
#import "DMGTypes.h"

NS_ASSUME_NONNULL_BEGIN

@implementation DMGInfo

- (id)copyWithZone:(nullable NSZone *)zone {
    DMGInfo *copy = [[[self class] allocWithZone:zone] init];
    copy->_imagePath = [_imagePath copy];
    copy->_bsdName = [_bsdName copy];
    copy->_bsdDevice = [_bsdDevice copy];
    copy->_mountPath = [_mountPath copy];
    copy->_volumeKind = [_volumeKind copy];
    copy->_isEncrypted = _isEncrypted;
    copy->_sizeBytes = _sizeBytes;
    return copy;
}

- (BOOL)isEqual:(id)object {
    if (self == object) return YES;
    if (![object isKindOfClass:[DMGInfo class]]) return NO;

    DMGInfo *other = (DMGInfo *)object;
    return [self.imagePath isEqualToString:other.imagePath] &&
           ((self.bsdName == nil && other.bsdName == nil) || [self.bsdName isEqualToString:other.bsdName]);
}

- (NSUInteger)hash {
    return self.imagePath.hash ^ self.bsdName.hash;
}

- (NSString *)summary {
    return [NSString stringWithFormat:@"[%@] %@ → %@ (%@/%@, %@)",
            _bsdName ?: @"?",
            _imagePath.lastPathComponent,
            _mountPath ?: @"not-mounted",
            _volumeKind ?: @"?",
            _isEncrypted ? @"encrypted" : @"plain",
            DMGDisplaySizeString(_sizeBytes)];
}

- (NSString *)description {
    return [self summary];
}

@end

NS_ASSUME_NONNULL_END
