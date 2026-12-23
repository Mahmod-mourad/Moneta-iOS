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
            let all = url.path.contains("acc_main") ? Array(0..<count) : []
            let found = all.filter { search == nil || merchant($0).lowercased().contains(search ?? "") }
            let page = found.filter { $0 >= first }.prefix(limit)
            let next = page.last.flatMap { $0 < (found.last ?? 0) ? "\"\($0 + 1)\"" : nil } ?? "null"
            let json = "{\"items\":[\(page.map(row).joined(separator: ","))],\"nextCursor\":\(next)}"
            return HTTPResponse(status: 200, data: Data(json.utf8))
        }

        /// `-standInUncategorized` leaves the newest row without a category, so one can be suggested.
        private static let uncategorized = ProcessInfo.processInfo.arguments.contains("-standInUncategorized")

        private static func merchant(_ index: Int) -> String {
            if index == 0 { return uncategorized ? "Blue Bottle Coffee" : "Blue Bottle" }
            return "Shop \(index)"
        }

        private static func row(_ index: Int) -> String {
            let category = index == 0 && uncategorized ? "Uncategorized" : "Dining"
            let date = Date(timeIntervalSince1970: 1_797_700_000 - Double(index) * 3600)
                .formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
            return """
            {"id":"tx_\(index)","accountId":"acc_main","bookedAt":"\(date)","description":"Card payment",\
            "merchant":"\(merchant(index))","category":"\(category)","amount":"-4.50","currency":"EUR"}
            """
        }
    }
#endif
