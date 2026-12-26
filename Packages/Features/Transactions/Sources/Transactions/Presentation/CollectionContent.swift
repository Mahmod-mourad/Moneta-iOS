import Foundation

/// What the collection view shows, top to bottom: notices, the rows, then the footer.
struct CollectionContent: Equatable {
    enum SectionID: Hashable {
        case notices
        /// Rows of one day, with a header.
        case day(Date)
        /// Rows without a header.
        case flat
        case footer
    }

    struct Section: Hashable {
        let id: SectionID
        let ids: [String]
    }

    static let footerID = "footer"

    let sections: [Section]
    let rows: [String: Transaction]
    let notices: [String: TransactionNotice]
    let footer: TransactionFooter?

    static let empty = CollectionContent([], groupedByDay: false, notices: [], footer: nil, calendar: .current)

    init(
        _ transactions: [Transaction],
        groupedByDay: Bool,
        notices: [TransactionNotice],
        footer: TransactionFooter?,
        calendar: Calendar
    ) {
        // UIKit stops the app when an id is in the list twice, and the bank decides what a search finds.
        var rows: [String: Transaction] = [:]
        let transactions = transactions.filter { row in
            guard rows[row.id] == nil else { return false }
            rows[row.id] = row
            return true
        }
        var sections: [Section] = []
        let noticeIDs = notices.map { "notice:\($0)" }
        if !notices.isEmpty { sections.append(Section(id: .notices, ids: noticeIDs)) }
        if groupedByDay {
            sections += DayGroup.grouping(transactions, calendar: calendar).map {
                Section(id: .day($0.day), ids: $0.rows.map(\.id))
            }
        } else if !transactions.isEmpty {
            sections.append(Section(id: .flat, ids: transactions.map(\.id)))
        }
        if footer != nil { sections.append(Section(id: .footer, ids: [Self.footerID])) }
        self.sections = sections
        self.footer = footer
        self.rows = rows
        self.notices = Dictionary(zip(noticeIDs, notices)) { first, _ in first }
    }

    /// The transaction that a tap on this item opens. A notice about one opens it too.
    func transactionToOpen(_ id: String) -> String? {
        if case let .needsAttention(_, first) = notices[id] { return first }
        return rows[id]?.id
    }

    /// The last rows: showing one of them asks for older ones.
    func isNearEnd(_ id: String) -> Bool {
        sections.last { $0.id != .footer }?.ids.suffix(10).contains(id) == true
    }
}
