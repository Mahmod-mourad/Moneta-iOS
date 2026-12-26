internal import CoreObjC
import Foundation

public enum IBANError: Error, Equatable, Sendable {
    case invalidLength
    case invalidCharacters
    case invalidChecksum
}

/// An IBAN whose shape and checksum are correct. It says nothing about whether the account exists.
public struct IBAN: Hashable, Sendable {
    /// Upper case, no spaces.
    public let value: String

    /// Reads it as it is typed or pasted: with spaces, small letters, Arabic digits and marks that nobody can see.
    public init(_ text: String) throws(IBANError) {
        let plain = TypedText.withASCIIDigits(TypedText.withoutInvisibleMarks(text))
        let compact = plain.filter { !$0.isWhitespace }
        switch IBANValidator.validate(compact) {
        case .valid: value = compact.uppercased()
        case .invalidLength: throw .invalidLength
        case .invalidCharacters: throw .invalidCharacters
        case .invalidChecksum: throw .invalidChecksum
        }
    }

    /// In groups of four, as printed on statements.
    public var grouped: String {
        stride(from: 0, to: value.count, by: 4)
            .map { String(value.dropFirst($0).prefix(4)) }
            .joined(separator: " ")
    }
}
