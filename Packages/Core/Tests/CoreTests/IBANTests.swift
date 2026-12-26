import Testing
@testable import Core

/// The valid values are the public examples from the IBAN registry.
struct IBANTests {
    @Test(arguments: [
        "DE89370400440532013000", "GB82WEST12345698765432", "AE070331234567890123456",
        "SA0380000000608010167519", "EG380019000500000000263180002"
    ])
    func acceptsRegistryExamples(text: String) throws {
        #expect(try IBAN(text).value == text)
    }

    @Test func ignoresSpacesAndCase() throws {
        let iban = try IBAN(" de89 3704 0044 0532 0130 00 ")
        #expect(iban.value == "DE89370400440532013000")
        #expect(iban.grouped == "DE89 3704 0044 0532 0130 00")
    }

    /// Copied from a message or a PDF file in Arabic.
    @Test(arguments: [
        "\u{200F}DE89370400440532013000\u{200F}", "\u{2066}DE89 3704 0044 0532 0130 00\u{2069}",
        "DE89\u{00A0}3704\u{00A0}0044\u{00A0}0532\u{00A0}0130\u{00A0}00", "\u{FEFF}DE89370400440532013000",
        "DE٨٩٣٧٠٤٠٠٤٤٠٥٣٢٠١٣٠٠٠", "DE۸۹۳۷۰۴۰۰۴۴۰۵۳۲۰۱۳۰۰۰"
    ])
    func readsAPaste(text: String) throws {
        #expect(try IBAN(text).value == "DE89370400440532013000")
    }

    @Test(arguments: [
        ("DE89370400440532013001", IBANError.invalidChecksum),
        ("DE88370400440532013000", .invalidChecksum),
        ("GB82WEST12345698765423", .invalidChecksum),
        ("", .invalidLength),
        ("DE8937040044", .invalidLength),
        ("DE89370400440532013000000000000000000", .invalidLength),
        ("DE89-3704-0044-0532-0130-00", .invalidCharacters),
        ("1289370400440532013000", .invalidCharacters),
        ("DEAB370400440532013000", .invalidCharacters),
        ("DE89370400440532ß13000", .invalidCharacters)
    ])
    func refusesWithTheReason(text: String, reason: IBANError) {
        #expect(throws: reason) { try IBAN(text) }
    }
}
