import Foundation

/// What the collection view shows: the sections in order and the rows by id.
struct CollectionContent: Equatable {
    struct Section: Hashable {
        /// Nil when the rows are not grouped by day.
        let day: Date?
        let ids: [String]
    }

    let sections: [Section]
    let rows: [String: Transaction]

    static let empty = CollectionContent(sections: [], rows: [:])

    init(sections: [Section], rows: [String: Transaction]) {
        self.sections = sections
        self.rows = rows
    }

    init(_ transactions: [Transaction], groupedByDay: Bool, calendar: Calendar) {
        sections = groupedByDay
            ? DayGroup.grouping(transactions, calendar: calendar).map { Section(day: $0.day, ids: $0.rows.map(\.id)) }
            : [Section(day: nil, ids: transactions.map(\.id))]
        rows = Dictionary(transactions.map { ($0.id, $0) }) { first, _ in first }
    }

    /// The last rows: showing one of them asks for older ones.
    func isNearEnd(_ id: String) -> Bool {
        sections.last?.ids.suffix(10).contains(id) == true
    }
}
