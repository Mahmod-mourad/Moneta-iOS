import Core
import SwiftUI

/// The words the person reads for each thing that can go wrong. Keys, not text: the strings
/// live in the catalog in English and Arabic, and the view picks the language.
struct AuthMessage: Equatable {
    let key: String

    init(_ error: AppError) {
        switch error {
        case .unauthorized: key = "auth.error.unauthorized"
        case .rateLimited: key = "auth.error.rateLimited"
        case .offline: key = "auth.error.offline"
        case .timeout: key = "auth.error.timeout"
        case .serverUnavailable: key = "auth.error.serverUnavailable"
        case .sessionExpired: key = "auth.error.sessionExpired"
        case .notFound, .validation, .unknown: key = "auth.error.unknown"
        }
    }

    init(_ error: CredentialsError) {
        switch error {
        case .emptyEmail: key = "auth.error.email.empty"
        case .invalidEmail: key = "auth.error.email.invalid"
        case .emptyPassword: key = "auth.error.password.empty"
        case .passwordTooLong: key = "auth.error.password.tooLong"
        }
    }

    var text: Text {
        Text(LocalizedStringKey(key), bundle: .module)
    }

    /// Every key this type can produce. A test checks each one has an English and an Arabic string.
    static let allKeys = [
        "auth.error.email.empty", "auth.error.email.invalid", "auth.error.password.empty",
        "auth.error.password.tooLong", "auth.error.unauthorized", "auth.error.rateLimited",
        "auth.error.offline", "auth.error.timeout", "auth.error.serverUnavailable",
        "auth.error.sessionExpired", "auth.error.unknown"
    ]
}
