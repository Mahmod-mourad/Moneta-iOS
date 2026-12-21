#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_CLOSED_ENUM(NSInteger, MNTIBANValidationResult) {
    MNTIBANValidationResultValid,
    MNTIBANValidationResultInvalidLength,
    MNTIBANValidationResultInvalidCharacters,
    MNTIBANValidationResultInvalidChecksum
} NS_SWIFT_NAME(IBANValidationResult);

/// ISO 13616 IBAN check: shape, then the ISO 7064 mod-97 checksum.
/// It does not check per-country lengths, or that the account exists.
NS_SWIFT_NAME(IBANValidator)
@interface MNTIBANValidator : NSObject

- (instancetype)init NS_UNAVAILABLE;

/// `iban` has no spaces. Letters may be either case.
+ (MNTIBANValidationResult)validate:(NSString *)iban NS_SWIFT_NAME(validate(_:));

@end

NS_ASSUME_NONNULL_END
