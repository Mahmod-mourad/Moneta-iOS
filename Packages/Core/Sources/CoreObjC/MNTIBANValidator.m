#import "MNTIBANValidator.h"

static NSUInteger const MNTMinimumLength = 15;
static NSUInteger const MNTMaximumLength = 34;

static BOOL MNTIsDigit(unichar c) { return c >= '0' && c <= '9'; }

static BOOL MNTIsLetter(unichar c) { return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z'); }

/// Two letters (country), two digits (check), then letters and digits. ASCII only.
static BOOL MNTHasValidCharacters(NSString *iban) {
    for (NSUInteger i = 0; i < iban.length; i++) {
        unichar c = [iban characterAtIndex:i];
        BOOL allowed = i < 2 ? MNTIsLetter(c) : (i < 4 ? MNTIsDigit(c) : (MNTIsDigit(c) || MNTIsLetter(c)));
        if (!allowed) {
            return NO;
        }
    }
    return YES;
}

/// The number is too long for any integer type, so the remainder is carried digit by digit.
/// The first four characters count last. A letter is two digits: A = 10 ... Z = 35.
static NSUInteger MNTMod97(NSString *iban) {
    NSUInteger remainder = 0;
    for (NSUInteger offset = 0; offset < iban.length; offset++) {
        unichar c = [iban characterAtIndex:(offset + 4) % iban.length];
        if (MNTIsDigit(c)) {
            remainder = (remainder * 10 + (c - '0')) % 97;
        } else {
            NSUInteger value = (c | 0x20) - 'a' + 10;
            remainder = (remainder * 100 + value) % 97;
        }
    }
    return remainder;
}

@implementation MNTIBANValidator

+ (MNTIBANValidationResult)validate:(NSString *)iban {
    if (iban.length < MNTMinimumLength || iban.length > MNTMaximumLength) {
        return MNTIBANValidationResultInvalidLength;
    }
    if (!MNTHasValidCharacters(iban)) {
        return MNTIBANValidationResultInvalidCharacters;
    }
    return MNTMod97(iban) == 1 ? MNTIBANValidationResultValid : MNTIBANValidationResultInvalidChecksum;
}

@end
