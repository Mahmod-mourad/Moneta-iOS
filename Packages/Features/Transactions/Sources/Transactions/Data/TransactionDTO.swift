import Core
import Foundation
import MonetaNetworking

struct TransactionDTO: Decodable, Sendable {
    let id: String
    let accountId: String
    let bookedAt: String
    let description: String
    let merchant: String
    let category: String
    let amount: String
    let currency: String
}

struct TransactionPageDTO: Decodable, Sendable {
    let items: [TransactionDTO]
    let nextCursor: String?
}

enum TransactionsEndpoints {
    static let pageSize = 50
    /// The most the server gives in one answer.
    static let largestPage = 100

    static func page(
        accountID: String,
        cursor: String? = nil,
        search: String? = nil,
        limit: Int = pageSize
    ) -> Endpoint<TransactionPageDTO> {
        var query = [URLQueryItem(name: "limit", value: String(limit))]
        if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
        if let search { query.append(URLQueryItem(name: "q", value: search)) }
        return .get("/accounts/\(accountID)/transactions", query: query)
    }
}

enum TransactionMapper {
    /// Nil when the currency, amount or time cannot be read exactly.
    static func transaction(from dto: TransactionDTO) -> Transaction? {
        let format = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        guard let currency = Currency(rawValue: dto.currency),
              let amount = Money(decimalString: dto.amount, currency: currency),
              let bookedAt = try? format.parse(dto.bookedAt)
        else { return nil }
        return Transaction(
            id: dto.id,
            accountID: dto.accountId,
            bookedAt: bookedAt,
            summary: dto.description,
            merchant: dto.merchant,
            category: dto.category,
            amount: amount
        )
    }
}
