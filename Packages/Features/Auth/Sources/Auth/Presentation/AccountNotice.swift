/// Something to tell the person in the account section. Keys, not text: the strings live in the
/// catalog in English and Arabic, and the view picks the language.
enum AccountNotice: Equatable, CaseIterable {
    /// The saved choice could not be read, so the switch is not shown.
    case lockUnreadable
    /// The new choice could not be saved.
    case lockSaveFailed
    /// Face ID, Touch ID or the passcode did not pass.
    case ownerCheckFailed
    /// The device has no passcode, so a lock would protect nothing.
    case noPasscode
    case ownerUnavailable
    /// This device could not remove the session.
    case logoutFailed

    var key: String {
        switch self {
        case .lockUnreadable: "auth.account.notice.lockUnreadable"
        case .lockSaveFailed: "auth.account.notice.lockSaveFailed"
        case .ownerCheckFailed: "auth.account.notice.ownerCheckFailed"
        case .noPasscode: "auth.account.notice.noPasscode"
        case .ownerUnavailable: "auth.account.notice.ownerUnavailable"
        case .logoutFailed: "auth.account.notice.logoutFailed"
        }
    }

    /// Every key this type can produce. A test checks each one has an English and an Arabic string.
    static var allKeys: [String] { allCases.map(\.key) }
}
