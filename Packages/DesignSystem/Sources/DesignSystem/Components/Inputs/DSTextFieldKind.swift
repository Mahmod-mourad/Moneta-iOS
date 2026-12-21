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
}

extension DSTextFieldKind {
    var autocorrects: Bool { self == .plain }

    var capitalizesAutomatically: Bool { self == .plain }

    var canRevealText: Bool { self == .password }

    var keyboard: UIKeyboardType {
        self == .email ? .emailAddress : .default
    }

    var contentType: UITextContentType? {
        switch self {
        case .plain: nil
        case .email: .emailAddress
        case .password: .password
        }
    }
}
