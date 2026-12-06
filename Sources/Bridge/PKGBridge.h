#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Objective-C facade over the C++ shadPS4 PKG extractor.
@interface PKGExtractor : NSObject

/// Extracts `pkgPath` into `outDir` (a sub-folder named after the title id is created).
/// `progress` receives a percent and a message ("F\t..." per file, "D\t<path>" when done,
/// any other string is a phase label). Return NO from the block to cancel.
/// Blocks until finished. Returns an empty string on success, otherwise an error message.
+ (NSString *)extractPackageAtPath:(NSString *)pkgPath
                       toDirectory:(NSString *)outDir
                          progress:(BOOL (^)(NSInteger percent, NSString *message))progress;

@end

NS_ASSUME_NONNULL_END
