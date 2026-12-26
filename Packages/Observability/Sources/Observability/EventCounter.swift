import Core
import Foundation

/// Counts events per day in one small file on the phone. Nothing is sent anywhere.
public actor EventCounter {
    /// Day (`2026-12-24`, in GMT), then event name, then how often.
    public typealias Counts = [String: [String: Int]]

    /// Today and the 13 days before it. Older ones go when the next event is counted.
    static let daysKept = 14
    private let file: JSONFile<Counts>
    private let now: @Sendable () -> Date
    private var counts: Counts

    public init(folder: URL, now: @escaping @Sendable () -> Date = { Date() }) {
        file = JSONFile(url: folder.appending(path: "events.json"))
        self.now = now
        counts = file.read() ?? [:]
    }

    public func record(_ event: AnalyticsEvent) {
        let today = now()
        let day = Self.name(of: today)
        let oldest = Self.name(of: today.addingTimeInterval(-Double(Self.daysKept - 1) * 86400))
        counts[day, default: [:]][event.name, default: 0] += 1
        // The names sort like the days they stand for.
        counts = counts.filter { $0.key >= oldest }
        file.write(counts)
    }

    private static func name(of date: Date) -> String { date.formatted(.iso8601.year().month().day()) }

    public func all() -> Counts { counts }

    public func clear() {
        counts = [:]
        file.remove()
    }
}
