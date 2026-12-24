#import <Foundation/Foundation.h>
#import <PDFKit/PDFKit.h>

NS_ASSUME_NONNULL_BEGIN

/// The error domain of a PDFKit call that raised an Objective-C exception, which Swift cannot catch (#232).
extern NSErrorDomain const TKPDFKitSafetyErrorDomain NS_SWIFT_NAME(PDFKitSafety.errorDomain);

/// The `userInfo` key holding the name of the exception PDFKit raised, "unknown" when it has none.
extern NSString * const TKPDFKitSafetyExceptionNameKey NS_SWIFT_NAME(PDFKitSafety.exceptionNameKey);

/// Calls into PDFKit that can raise an Objective-C exception, made safe to call from Swift.
NS_SWIFT_NAME(PDFKitSafety)
@interface TKPDFKitSafety : NSObject

/// The selection's attributed string, empty when PDFKit has none. When PDFKit raises an exception instead, such as
/// `NSInvalidArgumentException` for a run whose font is nil, the text is read once more, as the exception depends on
/// the moment and not on the PDF (#271). When that raises one too, returns nil and sets `error` with the exception's
/// name and reason. Whether PDFKit is left usable for the rest of that document afterward is unknown.
+ (nullable NSAttributedString *)attributedStringOfSelection:(PDFSelection *)selection
                                                       error:(NSError **)error
    NS_SWIFT_NAME(attributedString(of:));

- (instancetype)init NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
