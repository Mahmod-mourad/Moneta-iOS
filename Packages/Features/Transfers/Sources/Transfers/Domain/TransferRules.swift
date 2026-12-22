import Core
import Foundation

enum TransferField: Hashable, Sendable {
    case account
    case amount
    case recipientName
    case iban
    case reference
}

/// Why one field is not acceptable. Never carries what was typed.
enum FieldIssue: Equatable, Sendable {
    case accountMissing
    case amountMissing
    case amountInvalid
    case amountNotPositive
    case amountTooLarge
    case nameMissing
    case nameTooLong
    case ibanMissing
    case ibanInvalid(IBANError)
    case referenceTooLong
}

enum ValidationResult: Equatable, Sendable {
    case valid(ValidatedTransfer)
    case invalid([TransferField: FieldIssue])
}

/// The rules a transfer must pass before it is priced. The server checks them again, and also
/// the ones only it can know (funds, limit).
enum TransferRules {
    static let maxNameLength = 70
    static let maxReferenceLength = 140
    static let maxAmount = Decimal(string: "999999999.99", locale: Locale(identifier: "en_US_POSIX")) ?? 0

    static func validate(_ draft: TransferDraft) -> ValidationResult {
        var issues: [TransferField: FieldIssue] = [:]
        if draft.fromAccountID.isEmpty { issues[.account] = .accountMissing }
        let amount = amount(from: draft, issues: &issues)
        let name = name(from: draft.recipientName, issues: &issues)
        let iban = iban(from: draft.ibanText, issues: &issues)
        let reference = draft.reference.trimmingCharacters(in: .whitespacesAndNewlines)
        if reference.count > maxReferenceLength || hasControlCharacters(reference) {
            issues[.reference] = .referenceTooLong
        }
        guard issues.isEmpty, let amount, let name, let iban else { return .invalid(issues) }
        return .valid(ValidatedTransfer(
            fromAccountID: draft.fromAccountID, amount: amount,
            recipientName: name, iban: iban, reference: reference
        ))
    }

    private static func amount(from draft: TransferDraft, issues: inout [TransferField: FieldIssue]) -> Money? {
        let text = normalizedAmount(draft.amountText)
        guard !text.isEmpty else {
            issues[.amount] = .amountMissing
            return nil
        }
        guard let money = Money(decimalString: text, currency: draft.currency), !text.hasPrefix("-") else {
            issues[.amount] = .amountInvalid
            return nil
        }
        if money.amount <= 0 {
            issues[.amount] = .amountNotPositive
        } else if money.amount > maxAmount {
            issues[.amount] = .amountTooLarge
        } else {
            return money
        }
        return nil
    }

    private static func name(from text: String, issues: inout [TransferField: FieldIssue]) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            issues[.recipientName] = .nameMissing
        } else if name.count > maxNameLength || hasControlCharacters(name) {
            issues[.recipientName] = .nameTooLong
        } else {
            return name
        }
        return nil
    }

    private static func iban(from text: String, issues: inout [TransferField: FieldIssue]) -> IBAN? {
        guard !text.allSatisfy(\.isWhitespace) else {
            issues[.iban] = .ibanMissing
            return nil
        }
        do {
            return try IBAN(text)
        } catch {
            issues[.iban] = .ibanInvalid(error)
            return nil
        }
    }

    /// Arabic-Indic digits and the comma or Arabic decimal separator become plain ASCII, so a
    /// person typing in Arabic gets the same result. Spaces are dropped.
    static func normalizedAmount(_ text: String) -> String {
        var result = ""
        for character in text where !character.isWhitespace {
            switch character {
            case "٠" ... "٩", "۰" ... "۹": result.append(asciiDigit(character))
            case ",", "٫": result.append(".")
            default: result.append(character)
            }
        }
        return result
    }

    private static func asciiDigit(_ character: Character) -> Character {
        let value = character.unicodeScalars.first?.value ?? 0
        let base: UInt32 = value >= 0x06F0 ? 0x06F0 : 0x0660
        return Character(String(value - base))
    }

    private static func hasControlCharacters(_ text: String) -> Bool {
        text.unicodeScalars.contains { $0.properties.generalCategory == .control || isDirectionControl($0) }
    }

    /// Characters that change the reading direction. In a name they could reorder the Face ID text.
    private static func isDirectionControl(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x061C, 0x200E, 0x200F, 0x202A ... 0x202E, 0x2066 ... 0x2069: true
        default: false
        }
    }
}
