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
        let balance: Money

        public init(id: String, name: String, balance: Money) {
            self.id = id
            self.name = name
            self.balance = balance
        }
    }

    public struct Transaction: Sendable {
        let id: String
        let accountID: String
        let bookedAt: Date
        let merchant: String
        let category: String
        let amount: Money

        public init(id: String, accountID: String, bookedAt: Date, merchant: String, category: String, amount: Money) {
            self.id = id
            self.accountID = accountID
            self.bookedAt = bookedAt
            self.merchant = merchant
            self.category = category
            self.amount = amount
        }
    }

    let profile: Profile
    let accounts: [Account]
    let transactions: [Transaction]
    /// False when some rows could not be loaded or read. The export then says so.
    let isComplete: Bool
    /// True when the server could not be asked and the rows are the ones saved on this phone.
    let isStale: Bool
    let settings: [String: String]
    /// Day, then event, then how often.
    let usageCounts: [String: [String: Int]]

    public init(
        profile: Profile, accounts: [Account], transactions: [Transaction], isComplete: Bool, isStale: Bool,
        settings: [String: String], usageCounts: [String: [String: Int]]
    ) {
        self.profile = profile
        self.accounts = accounts
        self.transactions = transactions
        self.isComplete = isComplete
        self.isStale = isStale
        self.settings = settings
        self.usageCounts = usageCounts
    }
}

/// Collects the data. The app wires it to the other features, so Privacy depends on none of them.
public typealias PersonalDataSource = @Sendable () async throws -> PersonalData
