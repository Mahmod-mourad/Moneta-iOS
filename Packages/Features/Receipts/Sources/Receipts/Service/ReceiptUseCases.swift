import Core
import Foundation

/// From any picture to a draft that the person checks. Nothing is kept yet.
struct ReadReceiptUseCase: Sendable {
    let images: any ImagePreparing
    let recognizer: any TextRecognizing
    let parser: ReceiptParser
    let now: @Sendable () -> Date

    func execute(_ data: Data) async throws -> ReceiptDraft {
        let jpeg = try await images.prepare(data)
        try Task.checkCancellation()
        let blocks = try await recognizer.blocks(in: jpeg)
        try Task.checkCancellation()
        return ReceiptDraft(jpeg: jpeg, reading: parser.read(blocks, now: now()))
    }
}

struct FindMatchesUseCase: Sendable {
    let transactions: TransactionsProvider
    let calendar: Calendar
    let now: @Sendable () -> Date

    func execute(_ details: ReceiptDetails) async throws -> [ReceiptMatch] {
        guard details.total != nil else { return [] }
        let found = try await transactions(ReceiptMatcher.since(details.date, now: now()))
        return ReceiptMatcher.matches(for: details, in: found, calendar: calendar)
    }
}

/// Keeps what the person confirmed.
struct SaveReceiptUseCase: Sendable {
    /// Longer names are cut: the text comes from a picture and may be anything.
    static let longestMerchant = 80

    let repository: any ReceiptsRepository
    let now: @Sendable () -> Date

    enum Problem: Error, Equatable { case total }

    /// - Parameter totalText: As typed. Empty means that there is none.
    static func details(
        merchant: String, totalText: String, currency: Currency, date: Date?
    ) throws(Problem) -> ReceiptDetails {
        let text = AmountText.normalized(totalText)
        var total: Money?
        if !text.isEmpty {
            guard let money = Money(decimalString: text, currency: currency), money.amount > 0,
                  money.rounded() == money else { throw .total }
            total = money
        }
        let name = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        return ReceiptDetails(merchant: String(name.prefix(longestMerchant)), total: total, date: date)
    }

    func execute(_ details: ReceiptDetails, jpeg: Data, transactionID: String?) async throws {
        let receipt = Receipt(id: UUID(), transactionID: transactionID, details: details, addedAt: now())
        try await repository.add(receipt, jpeg: jpeg)
    }
}
