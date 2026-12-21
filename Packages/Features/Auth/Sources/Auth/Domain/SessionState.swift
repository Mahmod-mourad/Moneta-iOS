/// Why the user is signed out. The screen shows a banner only for ``expired``.
enum SignOutReason: Equatable, Sendable {
    /// Nothing was saved, for example on the very first launch.
    case noSession
    /// The user chose to log out.
    case loggedOut
    /// The server ended the session and it could not be renewed.
    case expired
}

/// Where the user stands: still checking, signed out, or signed in.
enum SessionState: Equatable, Sendable {
    /// The app just launched and has not found out yet.
    case restoring
    case signedOut(SignOutReason)
    case signedIn(UserProfile)

    var profile: UserProfile? {
        if case let .signedIn(profile) = self { profile } else { nil }
    }

    var isSignedIn: Bool { profile != nil }
}

/// Something that happened to the session.
enum SessionChange: Equatable, Sendable {
    /// The launch check finished. `nil` means there was no usable session.
    case restored(UserProfile?)
    case signedIn(UserProfile)
    case loggedOut
    case expired
}

extension SessionState {
    /// The state after `change`. A change that no longer makes sense is ignored: a late answer
    /// must not undo a newer one, and a stale expiry must not show a banner after a log out.
    func applying(_ change: SessionChange) -> SessionState {
        switch (self, change) {
        case let (_, .signedIn(profile)):
            .signedIn(profile)
        case let (.restoring, .restored(profile)):
            profile.map(SessionState.signedIn) ?? .signedOut(.noSession)
        case (.restoring, .expired), (.signedIn, .expired):
            .signedOut(.expired)
        case (.restoring, .loggedOut), (.signedIn, .loggedOut):
            .signedOut(.loggedOut)
        default:
            self
        }
    }
}
