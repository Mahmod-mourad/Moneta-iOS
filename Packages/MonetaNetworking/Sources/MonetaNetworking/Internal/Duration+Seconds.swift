import Foundation

extension Duration {
    /// The length as a `TimeInterval`, which is what `URLRequest` uses.
    var timeInterval: TimeInterval {
        let parts = components
        return TimeInterval(parts.seconds) + TimeInterval(parts.attoseconds) / 1e18
    }
}
