import Core
import Foundation

/// Everything the app knows about one person, handed over by the app for their export.
public struct PersonalData: Sendable {
    public struct Profile: Sendable {
        let name: String
        let email: String
        let memberSince: Date

        public init(name: String, email: String, memberSince: Date) {
            self.name = name
            self.email = email
            self.memberSince = memberSince
        }
    }

    public struct Account: Sendable {
        let id: String
        let name: String
        let kind: String
        let balance: Money

        public init(id: String, name: String, kind: String, balance: Money) {
            self.id = id
            self.name = name
            self.kind = kind
            self.balance = balance
        }
    }

    public struct Category: Sendable {
        /// The server's word, for the JSON file.
        let name: String
        /// In the language of the app, for the PDF.
        let title: String

        public init(name: String, title: String) {
            self.name = name
            self.title = title
        }
    }

    /// A limit per month for one category.
    public struct Budget: Sendable {
        let category: Category
        let limit: Money
        /// The percentage from which the person is told.
        let warnAt: Int

        public init(category: Category, limit: Money, warnAt: Int) {
            self.category = category
            self.limit = limit
            self.warnAt = warnAt
        }
    }

    /// What was read from a receipt and confirmed. The picture stays in the app.
    public struct Receipt: Sendable {
        let transactionID: String?
        let merchant: String
        let total: Money?
        let date: Date?
        let addedAt: Date

        public init(transactionID: String?, merchant: String, total: Money?, date: Date?, addedAt: Date) {
            self.transactionID = transactionID
            self.merchant = merchant
            self.total = total
            self.date = date
            self.addedAt = addedAt
        }
    }

    public struct Transaction: Sendable {
        public struct Texts: Sendable {
            let merchant: String
            /// The bank's own line about the transaction.
            let description: String
            /// What the person added.
            let note: String
            let tags: [String]

            public init(merchant: String, description: String, note: String = "", tags: [String] = []) {
                self.merchant = merchant
                self.description = description
                self.note = note
                self.tags = tags
            }
        }

        let id: String
        let accountID: String
        let bookedAt: Date
        let texts: Texts
        let category: Category
        let amount: Money

        public init(id: String, accountID: String, bookedAt: Date, texts: Texts, category: Category, amount: Money) {
            self.id = id
            self.accountID = accountID
            self.bookedAt = bookedAt
            self.texts = texts
            self.category = category
            self.amount = amount
        }
    }

    let profile: Profile
    let accounts: [Account]
    let transactions: [Transaction]
    let budgets: [Budget]
    let receipts: [Receipt]
    /// False when some accounts or rows could not be loaded or read. The export then says so.
    let isComplete: Bool
    /// True when the server could not be asked and the rows are the ones saved on this phone.
    let isStale: Bool
    let settings: [String: String]
    /// Day, then event, then how often.
    let usageCounts: [String: [String: Int]]

    public init(
        profile: Profile, accounts: [Account], transactions: [Transaction], budgets: [Budget],
        receipts: [Receipt], isComplete: Bool, isStale: Bool,
        settings: [String: String], usageCounts: [String: [String: Int]]
    ) {
        self.profile = profile
        self.accounts = accounts
        self.transactions = transactions
        self.budgets = budgets
        self.receipts = receipts
        self.isComplete = isComplete
        self.isStale = isStale
        self.settings = settings
        self.usageCounts = usageCounts
    }
}

/// Collects the data. The app wires it to the other features, so Privacy depends on none of them.
public typealias PersonalDataSource = @Sendable () async throws -> PersonalData
