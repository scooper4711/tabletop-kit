#import <PDFKit/PDFKit.h>

NS_ASSUME_NONNULL_BEGIN

/// A selection whose attributed string raises `NSInvalidArgumentException`, as PDFKit's own did in #232 for a run
/// whose font was nil. Written in Objective-C because an exception must not unwind through Swift frames.
NS_SWIFT_NAME(RaisingSelection)
@interface TKRaisingSelection : PDFSelection
@end

/// A selection whose attributed string raises an exception that has neither a name nor a reason.
NS_SWIFT_NAME(NamelessRaisingSelection)
@interface TKNamelessRaisingSelection : PDFSelection
@end

NS_ASSUME_NONNULL_END
