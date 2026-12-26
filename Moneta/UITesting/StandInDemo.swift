#if DEBUG
    import Foundation
    import MonetaNetworking

    /// `-standInDemo`, used by the "Moneta Demo" scheme: four months of somebody in Berlin, with a week in New York.
    /// UI tests use the plain rows of ``StandInFeed``, because they look for exact names and amounts.
    struct StandInDemo: Sendable {
        /// One transaction as the bank gives it. Amounts are in cents.
        struct Row: Equatable, Sendable {
            let id: String
            let bookedAt: Date
            let merchant: String
            let category: String
            let cents: Int
        }

        /// By account, newest first.
        private let rows: [String: [Row]]

        /// - Parameter now: Nothing is booked later than this.
        init?(arguments: [String], now: Date = Date()) {
            guard arguments.contains("-standInDemo") else { return nil }
            let calendar = Calendar(identifier: .gregorian)
            let today = calendar.startOfDay(for: now)
            let days = (0..<120).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
            var rows: [String: [Row]] = [:]
            for account in ["acc_main", "acc_travel", "acc_savings"] {
                rows[account] = days.enumerated()
                    .flatMap { Self.rows(of: account, on: $1, daysAgo: $0, calendar: calendar) }
                    .filter { $0.bookedAt <= now }
                    .sorted { $0.bookedAt > $1.bookedAt }
            }
            self.rows = rows
        }

        /// - Parameter sent: The transfers of this run, newest first. They are on top of the main account.
        func page(for url: URL, sent: [Row]) -> HTTPResponse {
            let account = url.pathComponents.dropLast().last ?? ""
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let value = { name in items.first { $0.name == name }?.value }
            let first = value("cursor").flatMap(Int.init) ?? 0
            let search = value("q")?.lowercased() ?? ""
            let found = ((account == "acc_main" ? sent : []) + (rows[account] ?? []))
                .filter { search.isEmpty || $0.merchant.lowercased().contains(search) }
            let page = found.dropFirst(first).prefix(value("limit").flatMap(Int.init) ?? 50)
            let next = first + page.count
            let json: [String: Any] = [
                "items": page.map { Self.json($0, account: account) },
                "nextCursor": next < found.count ? String(next) : NSNull()
            ]
            return HTTPResponse(status: 200, data: (try? JSONSerialization.data(withJSONObject: json)) ?? Data())
        }

        private static func json(_ row: Row, account: String) -> [String: String] {
            let cents = String(format: "%02d", abs(row.cents) % 100)
            return [
                "id": row.id, "accountId": account, "merchant": row.merchant, "category": row.category,
                "description": row.cents < 0 ? "Card payment" : "Bank transfer",
                "bookedAt": row.bookedAt.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)),
                "amount": "\(row.cents < 0 ? "-" : "")\(abs(row.cents) / 100).\(cents)",
                "currency": ["acc_travel": "USD", "acc_savings": "AED"][account] ?? "EUR"
            ]
        }
    }

    /// What is bought, and when.
    private extension StandInDemo {
        struct Shop {
            let name: String
            let category: String
            let cents: ClosedRange<Int>
            /// How often it is chosen, compared with the others.
            let weight: Int
        }

        struct Monthly {
            let day: Int
            let name: String
            let category: String
            let cents: Int
        }

        static let berlin = [
            Shop(name: "REWE", category: "Groceries", cents: 650...4_800, weight: 14),
            Shop(name: "Lidl", category: "Groceries", cents: 480...3_900, weight: 10),
            Shop(name: "Edeka", category: "Groceries", cents: 520...4_200, weight: 8),
            Shop(name: "Cafe Einstein", category: "Dining", cents: 340...1_450, weight: 12),
            Shop(name: "Doner Haus Mitte", category: "Dining", cents: 650...1_300, weight: 9),
            Shop(name: "Dean & David", category: "Dining", cents: 990...1_790, weight: 6),
            Shop(name: "BVG Ticket", category: "Transport", cents: 240...380, weight: 14),
            Shop(name: "Deutsche Bahn", category: "Transport", cents: 1_490...4_900, weight: 2),
            Shop(name: "dm Drogerie", category: "Health", cents: 420...2_400, weight: 5),
            Shop(name: "Apotheke am Markt", category: "Health", cents: 560...2_900, weight: 2),
            Shop(name: "Zalando", category: "Shopping", cents: 2_490...8_900, weight: 2),
            Shop(name: "IKEA", category: "Shopping", cents: 1_290...12_900, weight: 2),
            Shop(name: "Kino Babylon", category: "Entertainment", cents: 900...1_900, weight: 2)
        ]

        static let newYork = [
            Shop(name: "Joe's Pizza", category: "Dining", cents: 700...2_100, weight: 5),
            Shop(name: "Whole Foods", category: "Groceries", cents: 900...4_200, weight: 3),
            Shop(name: "Uber", category: "Transport", cents: 1_100...3_800, weight: 4),
            Shop(name: "Marriott", category: "Travel", cents: 14_900...18_900, weight: 2)
        ]

        static let monthly = [
            "acc_main": [
                Monthly(day: 1, name: "Salary ACME GmbH", category: "Income", cents: 312_000),
                Monthly(day: 3, name: "Hausverwaltung Mitte", category: "Rent", cents: -95_000),
                Monthly(day: 5, name: "Telekom Mobile", category: "Utilities", cents: -2_495),
                Monthly(day: 9, name: "Spotify", category: "Subscriptions", cents: -1_099),
                Monthly(day: 14, name: "Netflix", category: "Subscriptions", cents: -1_399),
                Monthly(day: 18, name: "Vattenfall", category: "Utilities", cents: -6_200)
            ],
            "acc_savings": [Monthly(day: 2, name: "Monthly saving", category: "Transfer", cents: 120_000)]
        ]

        static func rows(of account: String, on day: Date, daysAgo: Int, calendar: Calendar) -> [Row] {
            let start = Date(timeIntervalSinceReferenceDate: 0)
            let number = calendar.dateComponents([.day], from: start, to: day).day ?? 0
            var dice = Dice(state: UInt64(bitPattern: Int64(number)))
            let regular = (monthly[account] ?? []).filter { $0.day == calendar.component(.day, from: day) }.map {
                Row(
                    id: "\(account)_\(number)_\($0.name)", bookedAt: day.addingTimeInterval(8.5 * 3600),
                    merchant: $0.name, category: $0.category, cents: $0.cents
                )
            }
            guard let shops = shops(of: account, daysAgo: daysAgo) else { return regular }
            let bought = (0..<Int.random(in: 1...2, using: &dice)).map { index in
                let shop = pick(from: shops, using: &dice)
                let minutes = Int.random(in: 9 * 60...21 * 60, using: &dice)
                return Row(
                    id: "\(account)_\(number)_\(index)", bookedAt: day.addingTimeInterval(Double(minutes) * 60),
                    merchant: shop.name, category: shop.category, cents: -Int.random(in: shop.cents, using: &dice)
                )
            }
            return regular + bought
        }

        static func shops(of account: String, daysAgo: Int) -> [Shop]? {
            switch account {
            case "acc_main": berlin
            case "acc_travel" where (38...44).contains(daysAgo): newYork
            default: nil
            }
        }

        static func pick(from shops: [Shop], using dice: inout Dice) -> Shop {
            var roll = Int.random(in: 0..<shops.reduce(0) { $0 + $1.weight }, using: &dice)
            return shops.first { shop in
                roll -= shop.weight
                return roll < 0
            } ?? shops[0]
        }
    }

    /// SplitMix64. A day always throws the same numbers, so the history is the same at every start.
    private struct Dice: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var mixed = state
            mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
            mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
            return mixed ^ (mixed >> 31)
        }
    }
#endif
