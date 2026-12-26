import Core
import Foundation

/// Turns server bodies into domain values. Strict: an amount that is not exact to two decimals, an
/// unknown currency or an unknown status is refused, never guessed. After a submit, a refused body
/// is an unknown outcome, because the server may well have created the transfer.
enum TransferMapper {
    static func quote(from dto: QuoteDTO) -> Quote? {
        guard let amountCurrency = Currency(rawValue: dto.currency),
              let debitCurrency = Currency(rawValue: dto.debitCurrency),
              let amount = Money(decimalString: dto.amount, currency: amountCurrency),
              let fee = Money(decimalString: dto.fee, currency: debitCurrency),
              let debit = Money(decimalString: dto.debitAmount, currency: debitCurrency),
              let rate = rate(dto.rate)
        else { return nil }
        return Quote(
            id: dto.id, fromAccountID: dto.fromAccountId, amount: amount, rate: rate.value,
            fee: fee, debit: debit, expiresAt: dto.expiresAt
        )
    }

    static func receipt(from dto: TransferDTO) -> TransferReceipt? {
        guard let status = status(dto.status),
              let amountCurrency = Currency(rawValue: dto.currency),
              let debitCurrency = Currency(rawValue: dto.debitCurrency),
              let amount = Money(decimalString: dto.amount, currency: amountCurrency),
              let fee = Money(decimalString: dto.fee, currency: debitCurrency),
              let debit = Money(decimalString: dto.debitAmount, currency: debitCurrency),
              let rate = rate(dto.rate)
        else { return nil }
        return TransferReceipt(
            id: dto.id, status: status, amount: amount, debit: debit, fee: fee, rate: rate.value,
            recipientName: dto.recipient.name, iban: dto.recipient.iban, reference: dto.reference,
            createdAt: dto.createdAt, updatedAt: dto.updatedAt
        )
    }

    /// Two decimals, ASCII, no sign: what the server accepts.
    static func serverAmount(_ money: Money) -> String {
        money.amount.formatted(
            .number.locale(Locale(identifier: "en_US_POSIX")).precision(.fractionLength(2)).grouping(.never)
        )
    }

    private static func status(_ raw: String) -> TransferStatus? {
        switch raw {
        case "pending": .pending
        case "completed": .completed
        case "failed": .failed
        default: nil
        }
    }

    /// `.some(nil)` for no rate, `nil` for a rate that cannot be read.
    private static func rate(_ raw: String?) -> RateReading? {
        guard let raw else { return RateReading(value: nil) }
        // The system's parser would read "1.2.3" as 1.2.
        let parts = raw.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let value = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")), value > 0
        else { return nil }
        return RateReading(value: value)
    }

    private struct RateReading {
        let value: Decimal?
    }
}
