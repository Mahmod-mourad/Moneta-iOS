import Accounts
import Auth
import Budgets
import Core
import Foundation
import Insights
import Privacy
import Receipts
import Transactions

/// What the export needs from outside the person's session.
struct PersonDetails: Sendable {
    let profile: @MainActor @Sendable () -> AccountProfile?
    let language: @MainActor @Sendable () -> String
    let locale: @MainActor @Sendable () -> Locale
}

/// Asks every feature for what it knows about the person. Privacy depends on none of them.
@MainActor
struct PersonalDataCollector {
    let about: PersonDetails
    let accounts: AccountsModule
    let transactions: TransactionsModule
    let insights: InsightsModule
    let budgets: BudgetsModule
    let receipts: ReceiptsModule
    let counts: SessionCounts

    func collect() async throws -> PersonalData {
        // An export without its person would look complete and not be.
        guard let profile = about.profile() else { throw AppError.unknown }
        // The accounts first: the history covers the accounts that are saved, so a new one must be saved by then.
        let list = try await accounts.list()
        let history = try await transactions.history(since: .distantPast)
        // The rest is still worth having when one of these cannot be read. The export then says that it is not whole.
        let limits = try? await budgets.list()
        let kept = try? await receipts.saved()
        let locale = Locale(identifier: about.language())
        return PersonalData(
            profile: .init(name: profile.name, email: profile.email, memberSince: profile.memberSince),
            accounts: list.accounts.map { .init(id: $0.id, name: $0.name, kind: $0.kind, balance: $0.balance) },
            transactions: history.rows.map {
                .init(
                    id: $0.id, accountID: $0.accountID, bookedAt: $0.bookedAt,
                    texts: .init(
                        merchant: $0.merchant, description: $0.summary, note: $0.note, tags: $0.tags
                    ),
                    category: .init(
                        name: $0.category, title: TransactionsModule.categoryName($0.category, locale: locale)
                    ),
                    amount: $0.amount
                )
            },
            budgets: (limits?.budgets ?? []).map {
                .init(
                    category: .init(
                        name: $0.category, title: TransactionsModule.categoryName($0.category, locale: locale)
                    ),
                    limit: $0.limit, warnAt: $0.warnAt
                )
            },
            receipts: (kept ?? []).map {
                .init(
                    transactionID: $0.transactionID, merchant: $0.merchant, total: $0.total, date: $0.date,
                    addedAt: $0.addedAt
                )
            },
            isComplete: kept != nil && list.isComplete && history.isComplete && limits?.isComplete == true,
            isStale: list.isStale || history.isStale || limits?.isStale == true,
            settings: ["language": about.language(), "onDeviceModel": insights.isModelAllowed ? "on" : "off"],
            usageCounts: await counts.all()
        )
    }
}
