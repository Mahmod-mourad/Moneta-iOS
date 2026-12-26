import Core
import Foundation
import MonetaNetworking

struct BudgetDTO: Decodable, Sendable {
    let category: String
    let limit: String?
    let currency: String?
    let warnAt: Int?
    let version: Int

    /// Without a budget when it cannot be read: a wrong limit is worse than a missing one. The version is kept, or the
    /// person could never set a new budget there.
    var copy: ServerBudget {
        guard let limit else { return ServerBudget(category: category, budget: nil, version: version) }
        guard let currency = currency.flatMap(Currency.init(rawValue:)), let warnAt,
              let money = Money(decimalString: limit, currency: currency), money.amount > 0
        else { return ServerBudget(category: category, budget: nil, version: version, isReadable: false) }
        return ServerBudget(
            category: category, budget: Budget(category: category, limit: money, warnAt: warnAt), version: version
        )
    }
}

struct BudgetListDTO: Decodable, Sendable {
    let items: [BudgetDTO]
}

/// The whole budget, or a limit of null to remove it.
struct BudgetValueDTO: Encodable, Equatable, Sendable {
    let budget: Budget?

    private enum CodingKeys: CodingKey { case limit, currency, warnAt }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        guard let budget else { return try container.encodeNil(forKey: .limit) }
        let amount = budget.limit.amount.formatted(
            .number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(.fractionLength(2))
        )
        try container.encode(amount, forKey: .limit)
        try container.encode(budget.limit.currency.rawValue, forKey: .currency)
        try container.encode(budget.warnAt, forKey: .warnAt)
    }
}

enum BudgetEndpoints {
    static let list = Endpoint<BudgetListDTO>.get("/budgets")

    static func put(_ budget: Budget?, for category: String, over version: Int, editID: UUID) -> Endpoint<BudgetDTO> {
        var endpoint = Endpoint<BudgetDTO>(method: .put, path: "/budgets/\(category)")
        endpoint.body = BudgetValueDTO(budget: budget)
        endpoint.headers = ["If-Match": "\"\(version)\"", "Idempotency-Key": editID.uuidString]
        return endpoint
    }
}
