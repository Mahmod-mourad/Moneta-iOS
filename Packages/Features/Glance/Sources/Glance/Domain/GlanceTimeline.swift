import Foundation
import WidgetKit

/// What a widget shows from one moment on.
public struct GlanceEntry: TimelineEntry, Equatable, Sendable {
    enum State: Equatable, Sendable {
        /// Nobody is signed in, or the app has not saved anything yet.
        case empty
        case hidden
        /// - Parameter isOld: They were saved more than a day ago, and the widget says when.
        case shown(GlanceNumbers, isOld: Bool)
    }

    public let date: Date
    let state: State
    let language: String?
    var savedAt: Date?
    /// The warnings the person marked as seen.
    var seen: Set<String> = []
}

/// Works out the entries ahead of time, so that a widget stays right even when the app is not opened for days.
enum GlanceTimeline {
    static let maximumAge: TimeInterval = 24 * 3600

    /// - Returns: One entry for now, and one for each moment at which the numbers stop being current.
    static func entries(for glance: Glance?, seen: Set<String>, now: Date) -> [GlanceEntry] {
        guard let glance else { return [GlanceEntry(date: now, state: .empty, language: nil)] }
        guard case let .shown(numbers) = glance.content else {
            return [GlanceEntry(date: now, state: .hidden, language: glance.language)]
        }
        let changes = [glance.savedAt.addingTimeInterval(maximumAge), numbers.month.end].filter { $0 > now }
        return ([now] + changes.sorted()).map { date in
            // Also before the month: then the clock was changed, and nothing is certain.
            let isThisMonth = numbers.month.start <= date && date < numbers.month.end
            let isOld = date.timeIntervalSince(glance.savedAt) >= maximumAge || date < glance.savedAt
            return GlanceEntry(
                date: date, state: .shown(isThisMonth ? numbers : numbers.withoutMonth, isOld: isOld),
                language: glance.language, savedAt: glance.savedAt, seen: seen
            )
        }
    }
}
