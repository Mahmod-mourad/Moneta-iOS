import Foundation

/// How long to wait after a failed run: 2, 4, 8 seconds and so on, up to five minutes.
struct SyncBackoff: Sendable {
    var first: Double = 2
    var longest: Double = 300
    /// A factor around 1, so that many phones do not come back at the same moment after an outage.
    var jitter: @Sendable () -> Double = { Double.random(in: 0.8...1.2) }

    func delay(afterFailures count: Int) -> Duration {
        let steps = Double(min(max(count, 1), 16) - 1)
        return .seconds(min(first * pow(2, steps), longest) * jitter())
    }
}
