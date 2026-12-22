#import "TKPDFKitSafety.h"

NSErrorDomain const TKPDFKitSafetyErrorDomain = @"io.github.scooper4711.tabletop-kit.PDFKitSafety";
NSString * const TKPDFKitSafetyExceptionNameKey = @"ExceptionName";

@implementation TKPDFKitSafety

+ (nullable NSAttributedString *)attributedStringOfSelection:(PDFSelection *)selection error:(NSError **)error {
    @try {
        return selection.attributedString ?: [[NSAttributedString alloc] init];
    } @catch (NSException *exception) {
        if (error) {
            NSString *description = [NSString stringWithFormat:@"PDFKit raised %@ reading a selection's text: %@",
                                     exception.name, exception.reason ?: @"no reason given"];
            *error = [NSError errorWithDomain:TKPDFKitSafetyErrorDomain
                                         code:1
                                     userInfo:@{NSLocalizedDescriptionKey: description,
                                                TKPDFKitSafetyExceptionNameKey: exception.name}];
        }
        return nil;
    }
}

@end
