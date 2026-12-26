import Foundation

/// The address of a budget: `moneta://budgets/Groceries`. In a notification, in a remote push and from other apps.
public enum BudgetLink: Equatable, Sendable {
    case list
    case budget(String)

    public static let scheme = "moneta"
    private static let key = "link"

    /// Anything can open a link, so only an address that this app makes itself is accepted.
    public init?(_ url: URL) {
        guard url.scheme?.lowercased() == Self.scheme, url.host() == "budgets",
              url.query() == nil, url.fragment() == nil, url.user() == nil, url.port == nil
        else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        if parts.isEmpty {
            self = .list
        } else if parts.count == 1, BudgetRules.categories.contains(parts[0]) {
            self = .budget(parts[0])
        } else {
            return nil
        }
    }

    /// The link in a notification. Nil when there is none or it is not ours.
    public init?(userInfo: [AnyHashable: Any]) {
        guard let text = userInfo[Self.key] as? String, let url = URL(string: text) else { return nil }
        self.init(url)
    }

    static func userInfo(for category: String) -> [String: String] {
        [key: "\(scheme)://budgets/\(category)"]
    }
}
