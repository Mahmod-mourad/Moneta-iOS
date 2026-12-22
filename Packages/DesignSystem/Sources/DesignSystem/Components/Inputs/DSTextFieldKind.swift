import SwiftUI
import UIKit

/// What a ``DSTextField`` is for. The kind sets the keyboard, what the system may fill in and
/// whether the text can be hidden, so a screen cannot get one of them wrong.
public enum DSTextFieldKind: CaseIterable, Sendable {
    /// Free text. The system defaults.
    case plain
    /// An email address: email keyboard, no autocorrection, no capital letters.
    case email
    /// A password: hidden by default with a button to show it, filled in by the system's password manager.
    case password
    /// An amount typed with the decimal pad: no autocorrection, no capital letters.
    case decimal
    /// A code such as an IBAN: letters in capitals, no autocorrection, no suggestions.
    case code
}

extension DSTextFieldKind {
    var autocorrects: Bool { self == .plain }

    var capitalizesAutomatically: Bool { self == .plain }
    var capitalizesCharacters: Bool { self == .code }

    var canRevealText: Bool { self == .password }

    /// Emails, amounts and codes are written left to right in every language. In an Arabic layout
    /// the text would otherwise start at the right edge and the digits of an IBAN would be hard
    /// to read back.
    var isLeftToRight: Bool { self == .email || self == .decimal || self == .code }

    var keyboard: UIKeyboardType {
        switch self {
        case .email: .emailAddress
        case .decimal: .decimalPad
        case .code: .asciiCapable
        case .plain, .password: .default
        }
    }

    var contentType: UITextContentType? {
        switch self {
        case .plain, .decimal, .code: nil
        case .email: .emailAddress
        case .password: .password
        }
    }
}

extension DSTextFieldKind {
    var capitalization: TextInputAutocapitalization {
        if capitalizesCharacters { return .characters }
        return capitalizesAutomatically ? .sentences : .never
    }
}
