import Foundation

struct DayGroup: Identifiable, Equatable, Sendable {
    /// The start of the day in the person's time zone.
    let day: Date
    let rows: [Transaction]

    var id: Date { day }

    /// `rows` must already be newest first.
    static func grouping(_ rows: [Transaction], calendar: Calendar) -> [DayGroup] {
        var groups: [(day: Date, rows: [Transaction])] = []
        for row in rows {
            let day = calendar.startOfDay(for: row.bookedAt)
            if groups.last?.day == day {
                groups[groups.count - 1].rows.append(row)
            } else {
                groups.append((day, [row]))
            }
        }
        return groups.map { DayGroup(day: $0.day, rows: $0.rows) }
    }
}
