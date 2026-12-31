import Foundation
import LocalAuthentication
import Security
import Testing
@testable import Transfers

/// The real Keychain. The simulator has no Secure Enclave keys, so this is the software key of a debug build. Nobody
/// can show a face in a unit test: that part is in `docs/manual-checks.md`.
struct PhoneTransferSignerTests {
    private let tag = "com.moneta.tests.\(UUID().uuidString)"

    @Test func aKeyStaysUntilItIsDeleted() async throws {
        let signer = PhoneTransferSigner(tag: tag)
        #expect(try await signer.publicKey() == nil)
        let made = try TransferKeyItem.publicHalf(of: TransferKeyItem(tag: tag).make())
        #expect(try await signer.publicKey() == made)
        try signer.deleteKey()
        #expect(try await signer.publicKey() == nil)
        #expect(throws: Never.self) { try signer.deleteKey() }
    }

    @Test func aNewKeyTakesThePlaceOfTheOldOne() async throws {
        let item = TransferKeyItem(tag: tag)
        defer { try? item.delete() }
        let old = try TransferKeyItem.publicHalf(of: item.make())
        let new = try TransferKeyItem.publicHalf(of: item.make())
        #expect(old != new)
        #expect(try await PhoneTransferSigner(tag: tag).publicKey() == new)
    }

    /// The bank gets the public half as SPKI: 26 bytes that say "P-256", then the point.
    @Test func thePublicHalfIsWhatTheBankReads() throws {
        let item = TransferKeyItem(tag: tag)
        defer { try? item.delete() }
        let key = try TransferKeyItem.publicHalf(of: item.make())
        #expect(key.count == 91)
        #expect(key.base64EncodedString().hasPrefix("MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAE"))
    }
}
