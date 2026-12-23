#import "TKPDFKitSafety.h"

NSErrorDomain const TKPDFKitSafetyErrorDomain = @"io.github.scooper4711.tabletop-kit.PDFKitSafety";
NSString * const TKPDFKitSafetyExceptionNameKey = @"ExceptionName";

@implementation TKPDFKitSafety

+ (nullable NSAttributedString *)attributedStringOfSelection:(PDFSelection *)selection error:(NSError **)error {
    @try {
        return selection.attributedString ?: [[NSAttributedString alloc] init];
    } @catch (NSException *exception) {
        if (error) {
            // Declared nonnull, but a nil in the dictionary below would raise a second exception from this handler.
            NSString *name = exception.name ?: @"unknown";
            NSString *description = [NSString stringWithFormat:@"PDFKit raised %@ reading a selection's text: %@",
                                     name, exception.reason ?: @"no reason given"];
            *error = [NSError errorWithDomain:TKPDFKitSafetyErrorDomain
                                         code:1
                                     userInfo:@{NSLocalizedDescriptionKey: description,
                                                TKPDFKitSafetyExceptionNameKey: name}];
        }
        return nil;
    }
}

@end
