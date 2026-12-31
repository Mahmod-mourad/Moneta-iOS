import Foundation

/// The address of a transfer that was sent: `moneta://transfers/trf_00001`. The bank puts it in a push when a transfer
/// ends.
public struct TransferLink: Hashable, Sendable {
    public let id: String

    private static let key = "link"

    /// Anything can open a link, so only the shape of the bank's own ids is accepted. Whether there is such a transfer,
    /// and whose it is, the bank decides.
    public init?(_ url: URL) {
        guard url.scheme?.lowercased() == "moneta", url.host() == "transfers",
              url.query() == nil, url.fragment() == nil, url.user() == nil, url.port == nil
        else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count == 1, Self.isID(parts[0]) else { return nil }
        id = parts[0]
    }

    /// The link in a notification. Nil when there is none or it is not ours.
    public init?(userInfo: [AnyHashable: Any]) {
        guard let text = userInfo[Self.key] as? String, let url = URL(string: text) else { return nil }
        self.init(url)
    }

    private static func isID(_ text: String) -> Bool {
        let digits = text.dropFirst("trf_".count)
        return text.hasPrefix("trf_") && (1 ... 64).contains(digits.count)
            && digits.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
    }
}
