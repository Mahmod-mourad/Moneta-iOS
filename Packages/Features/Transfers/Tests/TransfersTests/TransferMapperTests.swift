import Core
import Foundation
import Testing
@testable import Transfers

struct TransferMapperTests {
    @Test(arguments: [
        ("1", "1.00"), ("12.5", "12.50"), ("0.07", "0.07"), ("1000000", "1000000.00"),
        ("999999999.99", "999999999.99")
    ])
    func writesTwoDecimalsWithoutGrouping(text: String, expected: String) {
        let money = amount(text)
        #expect(TransferMapper.serverAmount(money) == expected)
    }

    @Test func writesAmountsTheSameInAnArabicLocale() {
        let money = Money(amount: Decimal(string: "12.5") ?? 0, currency: .egp)
        #expect(TransferMapper.serverAmount(money) == "12.50")
    }

    @Test(arguments: ["0.920000", "1.087000"])
    func readsARate(raw: String) throws {
        let json = quoteJSON.replacingOccurrences(of: "0.920000", with: raw)
        let dto = try JSONDecoder.iso.decode(QuoteDTO.self, from: Data(json.utf8))
        #expect(TransferMapper.quote(from: dto)?.rate == Decimal(
            string: raw,
            locale: Locale(identifier: "en_US_POSIX")
        ))
    }

    @Test(arguments: ["0", "-1", "abc", "1,5", "١.٥", "1.2.3", "1.", ""])
    func refusesABadRate(raw: String) throws {
        let json = quoteJSON.replacingOccurrences(of: "\"0.920000\"", with: "\"\(raw)\"")
        let dto = try JSONDecoder.iso.decode(QuoteDTO.self, from: Data(json.utf8))
        #expect(TransferMapper.quote(from: dto) == nil)
    }

    @Test func noRateIsAllowedForTheSameCurrency() throws {
        let json = quoteJSON.replacingOccurrences(of: "\"0.920000\"", with: "null")
        let dto = try JSONDecoder.iso.decode(QuoteDTO.self, from: Data(json.utf8))
        #expect(TransferMapper.quote(from: dto)?.rate == nil)
        #expect(TransferMapper.quote(from: dto) != nil)
    }

    @Test(arguments: ["GBP", "", "eur"])
    func refusesAnUnsupportedCurrency(code: String) throws {
        let json = transferJSON.replacingOccurrences(of: "\"currency\":\"EUR\"", with: "\"currency\":\"\(code)\"")
        let dto = try JSONDecoder.iso.decode(TransferDTO.self, from: Data(json.utf8))
        #expect(TransferMapper.receipt(from: dto) == nil)
    }

    @Test(arguments: ["1e2", "100.001", "１００.００", "1,00", " 100.00"])
    func refusesAnAmountThatIsNotPlainTwoDecimals(raw: String) throws {
        let json = transferJSON.replacingOccurrences(of: "\"amount\":\"100.00\"", with: "\"amount\":\"\(raw)\"")
        let dto = try JSONDecoder.iso.decode(TransferDTO.self, from: Data(json.utf8))
        #expect(TransferMapper.receipt(from: dto) == nil)
    }
}

private extension JSONDecoder {
    static var iso: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
