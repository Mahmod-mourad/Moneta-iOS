@testable import Auth
import Foundation

enum Fixtures {
    static let layla = UserProfile(
        id: "u_1001", email: "demo@moneta.test", displayName: "Layla Hassan",
        memberSince: Date(timeIntervalSince1970: 1_678_752_000)
    )
    static let sam = UserProfile(
        id: "u_1002", email: "sam@moneta.test", displayName: "Sam Weber",
        memberSince: Date(timeIntervalSince1970: 1_722_556_800)
    )
}
