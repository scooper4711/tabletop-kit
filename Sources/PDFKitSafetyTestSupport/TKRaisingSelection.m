#import "TKRaisingSelection.h"

@implementation TKRaisingSelection

- (nullable NSAttributedString *)attributedString {
    @throw [NSException exceptionWithName:NSInvalidArgumentException
                                   reason:@"setObject:forKey: object cannot be nil (key: NSFont)"
                                 userInfo:nil];
}

@end
