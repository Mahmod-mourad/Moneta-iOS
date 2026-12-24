import Core
import Foundation
import MonetaNetworking

/// What a receipt says, as it is sent. There is no field for the picture, and the server refuses one.
struct ReceiptValueDTO: Codable, Equatable, Sendable {
    let transactionId: String?
    let merchant: String
    let total: String?
    let currency: String?
    /// A day and not a moment, or a phone in another time zone would show the day before.
    let date: String?
    let addedAt: String

    private enum CodingKeys: CodingKey { case transactionId, merchant, total, currency, date, addedAt }

    init(_ receipt: Receipt) {
        transactionId = receipt.transactionID
        merchant = receipt.details.merchant
        total = receipt.details.total?.amount.formatted(
            .number.locale(Locale(identifier: "en_US_POSIX")).grouping(.never).precision(.fractionLength(2))
        )
        currency = receipt.details.total?.currency.rawValue
        date = receipt.details.date?.formatted(ReceiptDay.style)
        addedAt = receipt.addedAt.formatted(.iso8601)
    }

    /// Every field is sent, also an empty one: the server wants the whole receipt.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(transactionId, forKey: .transactionId)
        try container.encode(merchant, forKey: .merchant)
        try container.encode(total, forKey: .total)
        try container.encode(currency, forKey: .currency)
        try container.encode(date, forKey: .date)
        try container.encode(addedAt, forKey: .addedAt)
    }

    /// Nil when it cannot be read: a receipt with half of its values would look like all of it.
    func receipt(id: UUID) -> Receipt? {
        guard let addedAt = try? Date(addedAt, strategy: .iso8601) else { return nil }
        var details = ReceiptDetails(merchant: merchant)
        if let total {
            guard let currency = currency.flatMap(Currency.init(rawValue:)),
                  let money = Money(decimalString: total, currency: currency), money.amount > 0 else { return nil }
            details.total = money
        }
        if let date {
            guard let day = try? Date(date, strategy: ReceiptDay.style.parseStrategy) else { return nil }
            details.date = day
        }
        return Receipt(id: id, transactionID: transactionId, details: details, addedAt: addedAt, hasPicture: false)
    }
}

private enum ReceiptDay {
    static var style: Date.VerbatimFormatStyle {
        .init(
            format: "\(year: .padded(4))-\(month: .twoDigits)-\(day: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: .receipts
        )
    }
}

struct ReceiptDTO: Decodable, Sendable {
    let id: UUID
    let value: ReceiptValueDTO

    private enum CodingKeys: CodingKey { case id }

    init(from decoder: any Decoder) throws {
        id = try decoder.container(keyedBy: CodingKeys.self).decode(UUID.self, forKey: .id)
        value = try ReceiptValueDTO(from: decoder)
    }
}

struct ReceiptListDTO: Decodable, Sendable {
    let items: [ReceiptDTO]
}

enum ReceiptEndpoints {
    static let list = Endpoint<ReceiptListDTO>.get("/receipts")

    static func put(_ value: ReceiptValueDTO, id: String) -> Endpoint<ReceiptDTO> {
        var endpoint = Endpoint<ReceiptDTO>(method: .put, path: "/receipts/\(id)")
        endpoint.body = value
        return endpoint
    }

    static func delete(id: String) -> Endpoint<EmptyResponse> { .delete("/receipts/\(id)") }
}
