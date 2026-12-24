#import "TKRaisingSelection.h"

@implementation TKRaisingSelection

- (nullable NSAttributedString *)attributedString {
    @throw [NSException exceptionWithName:NSInvalidArgumentException
                                   reason:@"setObject:forKey: object cannot be nil (key: NSFont)"
                                 userInfo:nil];
}

@end

@implementation TKOnceRaisingSelection

- (nullable NSAttributedString *)attributedString {
    _readCount += 1;
    return _readCount == 1 ? [super attributedString] : [[NSAttributedString alloc] initWithString:@"GOBLIN"];
}

@end

/// NSException declares its name nonnull, so a nil one has to come from a subclass.
@interface TKNamelessException : NSException
@end

@implementation TKNamelessException

- (NSExceptionName)name {
    NSExceptionName missing = nil;
    return missing;
}

@end

@implementation TKNamelessRaisingSelection

- (nullable NSAttributedString *)attributedString {
    @throw [[TKNamelessException alloc] initWithName:NSGenericException reason:nil userInfo:nil];
}

@end
