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
        let found = try await transactions(ReceiptMatcher.since(details.day?.date(in: calendar), now: now()))
        return ReceiptMatcher.matches(for: details, in: found, calendar: calendar)
    }
}

/// Keeps what the person confirmed.
struct SaveReceiptUseCase: Sendable {
    /// Longer names are cut: the text comes from a picture and may be anything.
    static let longestMerchant = 80
    /// The server's limit. Without one, a misread code could be kept as a total that no field can hold.
    private static let largest = Decimal(999_999_999_999)

    let repository: any ReceiptsRepository
    let now: @Sendable () -> Date

    enum Problem: Error, Equatable { case total }

    /// - Parameter totalText: As typed. Empty means that there is none.
    static func details(
        merchant: String, totalText: String, currency: Currency, day: ReceiptDay?
    ) throws(Problem) -> ReceiptDetails {
        let text = AmountText.normalized(totalText)
        var total: Money?
        if !text.isEmpty {
            guard let money = Money(decimalString: text, currency: currency), money.amount > 0, money.amount <= largest,
                  money.rounded() == money else { throw .total }
            total = money
        }
        return ReceiptDetails(merchant: name(merchant), total: total, day: day)
    }

    /// Without line breaks, control characters and marks that turn text around, and never longer than the server allows. It counts in UTF-16.
    static func name(_ text: String) -> String {
        // Long before the limit, so that a pasted book is not taken apart letter by letter.
        let start = String(text.prefix(longestMerchant * 2)).unicodeScalars.filter { !TypedText.isInvisibleMark($0) }
        // Not `CharacterSet.controlCharacters`: that has the joiners inside emoji and Persian words too.
        let words = start.split {
            $0.properties.generalCategory == .control || CharacterSet.newlines.contains($0)
        }
        var name = words.map { String(String.UnicodeScalarView($0)) }.joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        while name.utf16.count > longestMerchant { name.removeLast() }
        return name
    }

    func execute(_ details: ReceiptDetails, jpeg: Data, transactionID: String?) async throws {
        let receipt = Receipt(id: UUID(), transactionID: transactionID, details: details, addedAt: now())
        try await repository.add(receipt, jpeg: jpeg)
    }
}
