import Foundation

/// Who is signed in. Plain data: it has no tokens and never leaves the Auth feature as a DTO.
struct UserProfile: Equatable, Sendable {
    let id: String
    let email: String
    let displayName: String
    let memberSince: Date
}
