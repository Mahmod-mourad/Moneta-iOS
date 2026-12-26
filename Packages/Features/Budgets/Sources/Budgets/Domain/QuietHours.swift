import Foundation

/// A part of the day without notifications. It may go past midnight.
struct QuietHours: Codable, Equatable, Sendable {
    var isOn = false
    /// Minutes since midnight.
    var start = 22 * 60
    var end = 8 * 60

    /// When something may be shown: nil means now, a date means the end of the quiet hours.
    func delivery(at now: Date, calendar: Calendar) -> Date? {
        guard isOn, start != end else { return nil }
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let isQuiet = start < end ? (start..<end).contains(minute) : minute >= start || minute < end
        guard isQuiet else { return nil }
        // The calendar finds the time, because a day with a clock change does not have 24 hours.
        return calendar.nextDate(
            after: now, matching: DateComponents(hour: end / 60, minute: end % 60), matchingPolicy: .nextTime
        )
    }
}
