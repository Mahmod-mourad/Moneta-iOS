import Core
import Foundation

/// The machine-readable export. Amounts are text, because many readers turn a JSON number into a Double.
/// `version` goes up when a field changes its meaning.
enum ExportJSON {
    private struct File: Encodable {
        struct Profile: Encodable { let name, email, memberSince: String }
        struct Account: Encodable { let id, name, kind, balance, currency: String }
        struct Transaction: Encodable {
            let id, accountId, bookedAt, merchant, description, category, amount, currency, note: String
            let tags: [String]
        }

        struct Budget: Encodable { let category, limit, currency: String; let warnAtPercent: Int }

        struct Receipt: Encodable {
            let transactionId: String?
            let shop: String
            let total, currency, date: String?
            let addedAt: String
        }

        let format = "moneta-export"
        let version = 1
        let exportedAt: String
        let complete: Bool
        let fromSavedCopy: Bool
        let profile: Profile
        let accounts: [Account]
        let transactions: [Transaction]
        let budgets: [Budget]
        let receipts: [Receipt]
        let settings: [String: String]
        let usageCounts: [String: [String: Int]]
    }

    static func data(_ data: PersonalData, exportedAt: Date) throws -> Data {
        let file = File(
            exportedAt: exportedAt.formatted(.iso8601), complete: data.isComplete, fromSavedCopy: data.isStale,
            profile: .init(
                name: data.profile.name, email: data.profile.email,
                memberSince: data.profile.memberSince.formatted(.iso8601.year().month().day())
            ),
            accounts: data.accounts.map {
                .init(
                    id: $0.id, name: $0.name, kind: $0.kind,
                    balance: text($0.balance), currency: $0.balance.currency.rawValue
                )
            },
            transactions: data.transactions.map {
                .init(
                    id: $0.id, accountId: $0.accountID, bookedAt: $0.bookedAt.formatted(.iso8601),
                    merchant: $0.texts.merchant, description: $0.texts.description, category: $0.category.name,
                    amount: text($0.amount), currency: $0.amount.currency.rawValue,
                    note: $0.texts.note, tags: $0.texts.tags
                )
            },
            budgets: data.budgets.map {
                .init(
                    category: $0.category.name, limit: text($0.limit), currency: $0.limit.currency.rawValue,
                    warnAtPercent: $0.warnAt
                )
            },
            receipts: data.receipts.map(receipt),
            settings: data.settings, usageCounts: data.usageCounts
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(file)
    }

    private static func receipt(_ receipt: PersonalData.Receipt) -> File.Receipt {
        .init(
            transactionId: receipt.transactionID, shop: receipt.merchant,
            total: receipt.total.map(text), currency: receipt.total?.currency.rawValue,
            // A day as it is printed, so in the time zone in which it was read.
            date: receipt.date?.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()),
            addedAt: receipt.addedAt.formatted(.iso8601)
        )
    }

    private static func text(_ money: Money) -> String {
        money.amount.formatted(
            .number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(.fractionLength(2))
        )
    }
}
