import Core
import CoreGraphics
import Foundation
import Observation

/// A place in the picture and the field that it belongs to.
struct Mark: Equatable {
    /// The key of its name.
    let field: String
    let box: CGRect
}

/// The person checks what was read. Every field starts with the best guess and says how sure it is.
@MainActor
@Observable
final class ReviewViewModel {
    let draft: ReceiptDraft
    /// The transaction it was opened from. Then there is nothing to look for.
    let fixed: ReceiptTransaction?
    var merchant: String
    var totalText: String { didSet { totalIsWrong = false } }
    var currency: Currency
    /// Nil when it is not known.
    var date: Date?
    /// The person's choice. A match is offered and never chosen for them.
    var chosen: ReceiptTransaction?
    private(set) var matches: [ReceiptMatch] = []
    private(set) var matchesAreUnknown = false
    /// They were looked for, and there is none.
    var hasNoMatch: Bool { hasLooked && matches.isEmpty && !matchesAreUnknown }
    private var hasLooked = false
    private(set) var totalIsWrong = false
    private(set) var hasFailed = false
    /// Goes up each time saving did not work, so that it can be said aloud again.
    private(set) var failedAttempts = 0
    private(set) var isSaving = false
    private let firstCurrency: Currency
    private let locale: Locale
    private let find: FindMatchesUseCase
    private let keep: SaveReceiptUseCase

    init(
        draft: ReceiptDraft, for transaction: ReceiptTransaction?, locale: Locale,
        find: FindMatchesUseCase, save: SaveReceiptUseCase
    ) {
        self.draft = draft
        fixed = transaction
        chosen = transaction
        self.locale = locale
        self.find = find
        keep = save
        let reading = draft.reading
        merchant = reading.merchants.first?.value ?? ""
        totalText = reading.totals.first.map { Self.plain($0.value, locale) } ?? ""
        firstCurrency = reading.currencies.first?.value ?? transaction?.amount.currency ?? .eur
        currency = firstCurrency
        date = reading.dates.first?.value
    }

    /// Nil while the total is not an amount.
    var details: ReceiptDetails? {
        try? confirmed()
    }

    private func confirmed() throws(SaveReceiptUseCase.Problem) -> ReceiptDetails {
        try SaveReceiptUseCase.details(
            merchant: merchant, totalText: totalText, currency: currency,
            day: date.map { ReceiptDay($0, calendar: .receipts) }
        )
    }

    /// The guess that a field still shows. Nil once the person wrote something else.
    var shownMerchant: Candidate<String>? { draft.reading.merchants.first { $0.value == merchant } }
    var shownTotal: Candidate<Decimal>? { draft.reading.totals.first { plain($0.value) == totalText } }
    var shownDate: Candidate<Date>? { draft.reading.dates.first { $0.value == date } }
    /// Low when no currency was read: the field then shows one that is only likely.
    var currencyCertainty: Certainty? {
        let read = draft.reading.currencies
        if let shown = read.first(where: { $0.value == currency }) { return shown.certainty }
        return read.isEmpty && currency == firstCurrency ? .low : nil
    }

    /// Where the shown guesses are in the picture.
    var marks: [Mark] {
        [("receipts.shop", shownMerchant?.box), ("receipts.total", shownTotal?.box), ("receipts.date", shownDate?.box)]
            .compactMap { field, box in box.map { Mark(field: field, box: $0) } }
    }

    /// The chosen transaction has another amount. Only said, because of tips and split bills.
    var hasOtherAmount: Bool {
        guard let chosen, let total = details?.total else { return false }
        return chosen.amount.currency != total.currency || abs(chosen.amount.amount) != total.amount
    }

    func plain(_ amount: Decimal) -> String { Self.plain(amount, locale) }

    /// Looks for transactions again after an edit. Cancelled when there is another one.
    func findMatches() async {
        guard fixed == nil else { return }
        guard let details else { return matches = [] }
        do {
            let found = try await find.execute(details)
            try Task.checkCancellation()
            (matches, matchesAreUnknown, hasLooked) = (found, false, true)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            // It says nothing about a transaction that was chosen before.
            return (matches, matchesAreUnknown) = ([], true)
        }
        // By id: its category may have changed since it was chosen.
        if let chosen { self.chosen = matches.first { $0.id == chosen.id }?.transaction }
    }

    /// True when it is kept.
    func save() async -> Bool {
        guard !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }
        hasFailed = false
        do {
            try await keep.execute(try confirmed(), jpeg: draft.jpeg, transactionID: chosen?.id)
            return true
        } catch SaveReceiptUseCase.Problem.total {
            totalIsWrong = true
        } catch {
            AppLogger.make(category: "receipts").error("A receipt could not be saved")
            hasFailed = true
        }
        failedAttempts += 1
        return false
    }

    private static func plain(_ amount: Decimal, _ locale: Locale) -> String {
        amount.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(2)))
    }
}
