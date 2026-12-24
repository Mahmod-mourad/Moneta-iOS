import Accounts
import Auth
import Core
import Foundation
import Insights
import Privacy
import Transactions

/// What the export needs from outside the person's session.
struct PersonDetails: Sendable {
    let profile: @MainActor @Sendable () -> AccountProfile?
    let language: @MainActor @Sendable () -> String
}

/// Asks every feature for what it knows about the person. Privacy depends on none of them.
@MainActor
struct PersonalDataCollector {
    let about: PersonDetails
    let balances: @Sendable () async throws -> [AccountSummary]
    let savedAccounts: @Sendable () async throws -> [AccountSummary]
    let transactions: TransactionsModule
    let insights: InsightsModule
    let counts: SessionCounts

    func collect() async throws -> PersonalData {
        // An export without its person would look complete and not be.
        guard let profile = about.profile() else { throw AppError.unknown }
        let history = try await transactions.history(since: .distantPast)
        let (summaries, areSaved) = try await accounts()
        return PersonalData(
            profile: .init(name: profile.name, email: profile.email, memberSince: profile.memberSince),
            accounts: summaries.map { .init(id: $0.id, name: $0.name, balance: $0.balance) },
            transactions: history.rows.map {
                .init(
                    id: $0.id, accountID: $0.accountID, bookedAt: $0.bookedAt,
                    merchant: $0.merchant, category: $0.category, amount: $0.amount
                )
            },
            isComplete: history.isComplete, isStale: history.isStale || areSaved,
            settings: ["language": about.language(), "onDeviceModel": insights.isModelAllowed ? "on" : "off"],
            usageCounts: await counts.all()
        )
    }

    private func accounts() async throws -> (summaries: [AccountSummary], areSaved: Bool) {
        do {
            return (try await balances(), false)
        } catch {
            try Task.checkCancellation()
            return (try await savedAccounts(), true)
        }
    }
}
