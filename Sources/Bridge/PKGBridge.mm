#import "PKGBridge.h"
#include <functional>
#include <string>

using ProgressFn = std::function<bool(int, const std::string&)>;
std::string RunExtract(const std::string&, const std::string&, const ProgressFn&);

@implementation PKGExtractor

+ (NSString *)extractPackageAtPath:(NSString *)pkgPath
                       toDirectory:(NSString *)outDir
                          progress:(BOOL (^)(NSInteger, NSString *))progress {
    std::string pkg([pkgPath UTF8String]);
    std::string out([outDir UTF8String]);

    ProgressFn fn = [progress](int pct, const std::string& msg) -> bool {
        @autoreleasepool {
            NSString *m = [NSString stringWithUTF8String:msg.c_str()] ?: @"";
            return progress(pct, m) == YES;
        }
    };
    std::string err = RunExtract(pkg, out, fn);
    return [NSString stringWithUTF8String:err.c_str()] ?: @"";
}

@end
