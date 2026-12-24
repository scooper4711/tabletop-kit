#import <PDFKit/PDFKit.h>

NS_ASSUME_NONNULL_BEGIN

/// A selection whose attributed string raises `NSInvalidArgumentException`, as PDFKit's own did in #232 for a run
/// whose font was nil. Written in Objective-C because an exception must not unwind through Swift frames.
NS_SWIFT_NAME(RaisingSelection)
@interface TKRaisingSelection : PDFSelection
@end

/// A selection whose attributed string raises that exception the first time it is asked, and is "GOBLIN" after that,
/// as PDFKit reads the same label well at another moment (#271).
NS_SWIFT_NAME(OnceRaisingSelection)
@interface TKOnceRaisingSelection : TKRaisingSelection
/// How often the text was asked for.
@property (nonatomic, readonly) NSInteger readCount;
@end

/// A selection whose attributed string raises an exception that has neither a name nor a reason.
NS_SWIFT_NAME(NamelessRaisingSelection)
@interface TKNamelessRaisingSelection : PDFSelection
@end

NS_ASSUME_NONNULL_END
