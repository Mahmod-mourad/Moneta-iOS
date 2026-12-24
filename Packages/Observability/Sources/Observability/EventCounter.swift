import Core
import Foundation

/// Counts events per day in one small file on the phone. Nothing is sent anywhere.
public actor EventCounter: AnalyticsRecording {
    /// Day (`2026-12-24`, in GMT), then event name, then how often.
    public typealias Counts = [String: [String: Int]]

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
        let day = now().formatted(.iso8601.year().month().day())
        counts[day, default: [:]][event.name, default: 0] += 1
        for old in counts.keys.sorted().dropLast(Self.daysKept) { counts[old] = nil }
        file.write(counts)
    }

    public func all() -> Counts { counts }

    public func clear() {
        counts = [:]
        file.remove()
    }
}
