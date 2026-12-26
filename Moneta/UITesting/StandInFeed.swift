#if DEBUG
    import Foundation
    import MonetaNetworking

    /// 120 transactions on the main account, one per hour, so there is something to page and search.
    enum StandInFeed {
        /// `-standInRows 10000` gives the scroll measurement a long history.
        private static let count: Int = {
            let arguments = ProcessInfo.processInfo.arguments
            guard let flag = arguments.firstIndex(of: "-standInRows"), arguments.indices.contains(flag + 1)
            else { return 120 }
            return Int(arguments[flag + 1]) ?? 120
        }()

        static func page(for url: URL) -> HTTPResponse {
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let value = { name in items.first { $0.name == name }?.value }
            let first = value("cursor").flatMap(Int.init) ?? 0
            let limit = value("limit").flatMap(Int.init) ?? 50
            let search = value("q")?.lowercased()
            let isTravel = isReports && url.path.contains("acc_travel")
            let all = url.path.contains("acc_main") ? Array(0..<count) : isTravel ? Array(1_000..<1_020) : []
            let found = all.filter { search == nil || merchant($0).lowercased().contains(search ?? "") }
            let page = found.filter { $0 >= first }.prefix(limit)
            let next = page.last.flatMap { $0 < (found.last ?? 0) ? "\"\($0 + 1)\"" : nil } ?? "null"
            let rows = page.map { row($0, isTravel: isTravel) }.joined(separator: ",")
            let json = "{\"items\":[\(rows)],\"nextCursor\":\(next)}"
            return HTTPResponse(status: 200, data: Data(json.utf8))
        }

        /// `-standInUncategorized` leaves the newest row without a category, so one can be suggested.
        private static let uncategorized = ProcessInfo.processInfo.arguments.contains("-standInUncategorized")

        /// `-standInMonths` spreads the rows over the last 95 days in several categories, so that
        /// the last two full months have spending.
        private static let coversMonths = ProcessInfo.processInfo.arguments.contains("-standInMonths") || isReports
        private static let launch = Date()

        /// `-standInReports` adds salaries, refunds and transfers to these months, and dollars on the travel card.
        private static let isReports = ProcessInfo.processInfo.arguments.contains("-standInReports")

        /// `-standInMixed` is the same mix, all in the last minutes, so that it is in this month.
        private static let isMixed = ProcessInfo.processInfo.arguments.contains("-standInMixed")

        /// Newest first, as a bank gives them: the app stops asking when it is past the date it wants. A long history
        /// has more rows per day, so that it covers the same two years.
        private static func date(_ index: Int) -> Date {
            if isMixed { return launch.addingTimeInterval(-Double(index)) }
            return coversMonths
                ? launch.addingTimeInterval(-Double(index) * 19 * 3600 * min(1, 1_000 / Double(count)))
                : december.newest.addingTimeInterval(-Double(index) * december.gap)
        }

        /// The first 120 rows are in the newest December, whatever the year is, because tests ask about "December". They
        /// are an hour apart, or less in the first days of the month.
        private static let december: (newest: Date, gap: TimeInterval) = {
            let calendar = Calendar(identifier: .gregorian)
            let start = calendar.nextDate(
                after: launch, matching: DateComponents(month: 12, day: 1), matchingPolicy: .nextTime,
                direction: .backward
            ) ?? launch
            let newest = min(launch, start.addingTimeInterval(18.5 * 86400))
            return (newest, min(3600, newest.timeIntervalSince(start) / 121))
        }()

        private static func spending(_ index: Int) -> (category: String, amount: String) {
            guard coversMonths || isMixed else { return ("Dining", "-4.50") }
            let kinds = [("Groceries", "-62.35"), ("Dining", "-18.90"), ("Transport", "-7.20"), ("Rent", "-95.00")]
            if isReports, index % 10 == 9 {
                let others = [("Income", "2400.00"), ("Dining", "12.50"), ("Transfer", "-300.00")]
                return others[index / 10 % others.count]
            }
            return kinds[index % kinds.count]
        }

        /// `-standInUnreadable` gives the third row an amount that cannot be read, so no total can be shown.
        private static let hasUnreadableRow = ProcessInfo.processInfo.arguments.contains("-standInUnreadable")

        private static func merchant(_ index: Int) -> String {
            if index == 0 { return uncategorized ? "Blue Bottle Coffee" : "Blue Bottle" }
            return "Shop \(index)"
        }

        private static func row(_ index: Int, isTravel: Bool) -> String {
            let spending = spending(index)
            let amount = hasUnreadableRow && index == 2 ? "unreadable" : spending.amount
            let category = index == 0 && uncategorized ? "Uncategorized" : spending.category
            let date = date(isTravel ? index - 1_000 : index)
                .formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
            let (account, currency) = isTravel ? ("acc_travel", "USD") : ("acc_main", "EUR")
            let id = isTravel ? "tx_travel_\(index)" : "tx_\(index)"
            return """
            {"id":"\(id)","accountId":"\(account)","bookedAt":"\(date)","description":"Card payment",\
            "merchant":"\(merchant(index))","category":"\(category)","amount":"\(amount)","currency":"\(currency)"}
            """
        }
    }
#endif
