import Foundation

/// Accepts a proposal only when every part of it is known. Nil means "I did not understand".
struct QueryValidator {
    let context: QuestionContext
    let resolver: PeriodResolver

    func query(from proposal: QueryProposal) -> SpendingQuery? {
        guard proposal.categories.allSatisfy(Categories.all.contains),
              let range = resolver.range(proposal.period) else { return nil }
        // Income and spending do not add up to one number.
        let isMixed = proposal.asksForSpending || Set(proposal.categories).count > 1
        if proposal.categories.contains(Categories.income), isMixed { return nil }
        if let merchant = proposal.merchant, !context.merchants.contains(merchant) { return nil }
        var account: LedgerAccount?
        if let name = proposal.accountName {
            // Two accounts with one name: there is no telling which was meant.
            let named = context.accounts.filter { TextNormalizer.words($0.name) == TextNormalizer.words(name) }
            guard named.count == 1 else { return nil }
            account = named.first
        }
        return SpendingQuery(
            categories: Set(proposal.categories),
            range: range,
            aggregate: proposal.aggregate,
            merchant: proposal.merchant,
            account: account
        )
    }
}
