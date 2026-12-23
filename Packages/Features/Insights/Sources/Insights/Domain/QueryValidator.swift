import Foundation

/// Accepts a proposal only when every part of it is known. Nil means "I did not understand".
struct QueryValidator {
    let context: QuestionContext
    let resolver: PeriodResolver

    func query(from proposal: QueryProposal) -> SpendingQuery? {
        guard proposal.categories.allSatisfy(Categories.all.contains),
              let range = resolver.range(proposal.period) else { return nil }
        if let merchant = proposal.merchant, !context.merchants.contains(merchant) { return nil }
        let account = context.accounts.first { $0.name == proposal.accountName }
        if proposal.accountName != nil, account == nil { return nil }
        return SpendingQuery(
            categories: Set(proposal.categories),
            range: range,
            aggregate: proposal.aggregate,
            merchant: proposal.merchant,
            account: account
        )
    }
}
