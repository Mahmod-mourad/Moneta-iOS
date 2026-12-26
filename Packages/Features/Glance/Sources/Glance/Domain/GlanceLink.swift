import Foundation

/// Where a tap on a widget goes. It only opens a screen, behind the sign-in and the lock.
public enum GlanceLink: Equatable, Sendable {
    case home

    /// Only the exact address: anything can open a link.
    public init?(_ url: URL) {
        guard url == Self.home.url else { return nil }
        self = .home
    }

    var url: URL? { URL(string: "moneta://home") }

    /// The Budgets feature reads these.
    static func budgets(category: String?) -> URL? {
        URL(string: "moneta://budgets")?.appending(path: category ?? "")
    }
}
