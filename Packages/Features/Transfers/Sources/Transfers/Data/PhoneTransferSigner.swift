import CryptoKit
import Foundation
import LocalAuthentication
import Security

/// Signs transfers with a P-256 key that lives in the Secure Enclave and works only after Face ID or Touch ID.
///
/// The simulator has no such keys. Only there, and only in a debug build, a plain key in the Keychain takes its place.
/// See ADR 038.
public struct PhoneTransferSigner: TransferSigner {
    private let key: TransferKeyItem

    /// - Parameter tag: The name of the key in the Keychain.
    public init(tag: String = "com.moneta.app.transfer-key") {
        key = TransferKeyItem(tag: tag)
    }

    public var keepsKeyInSoftware: Bool { TransferKeyItem.isInSoftware }

    public func publicKey() async throws(SignerProblem) -> Data? {
        guard let found = try key.find(with: LAContext()) else { return nil }
        return try TransferKeyItem.publicHalf(of: found)
    }

    public func makeKey() async throws(SignerProblem) -> Data {
        var error: NSError?
        guard LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            throw SignerProblem(ownerCheck: error)
        }
        return try TransferKeyItem.publicHalf(of: key.make())
    }

    /// Asks for the owner first and hands that answer to the key. If the key itself asked, a closed sheet and a dead
    /// key
    /// would look the same.
    public func sign(_ payload: Data, reason: String) async throws(SignerProblem) -> Data {
        let context = LAContext()
        // No "Enter Passcode" button: the passcode cannot open this key.
        context.localizedFallbackTitle = ""
        do {
            let passed = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics, localizedReason: reason
            )
            guard passed else { throw SignerProblem.notRecognised }
        } catch {
            throw SignerProblem(ownerCheck: error)
        }
        guard let found = try key.find(with: context) else { throw .keyInvalidated }
        var error: Unmanaged<CFError>?
        guard let signature = SecKeyCreateSignature(
            found, .ecdsaSignatureMessageX962SHA256, payload as CFData, &error
        ) as Data? else { throw SignerProblem(signing: error?.takeRetainedValue()) }
        return signature
    }

    public func deleteKey() throws(SignerProblem) {
        try key.delete()
    }
}

/// The one key in the Keychain.
struct TransferKeyItem {
    let tag: String

    static var isInSoftware: Bool {
        #if DEBUG && targetEnvironment(simulator)
            true
        #else
            false
        #endif
    }

    private var identity: [CFString: Any] {
        [kSecClass: kSecClassKey, kSecAttrApplicationTag: Data(tag.utf8)]
    }

    /// `context` is the owner check that has just passed, so that the Enclave does not ask a second time.
    func find(with context: LAContext) throws(SignerProblem) -> SecKey? {
        let query = identity.merging([kSecReturnRef: true, kSecUseAuthenticationContext: context]) { _, new in new }
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let item, CFGetTypeID(item) == SecKeyGetTypeID() else { throw .failed }
        let key = unsafeDowncast(item, to: SecKey.self)
        // A debug build that was installed before may have left one in software. It does not count.
        guard Self.isInSoftware || Self.isInEnclave(key) else { return nil }
        return key
    }

    func make() throws(SignerProblem) -> SecKey {
        try delete()
        var attributes: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom, kSecAttrKeySizeInBits: 256
        ]
        var privateHalf: [CFString: Any] = [kSecAttrIsPermanent: true, kSecAttrApplicationTag: Data(tag.utf8)]
        if Self.isInSoftware {
            privateHalf[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        } else {
            attributes[kSecAttrTokenID] = kSecAttrTokenIDSecureEnclave
            privateHalf[kSecAttrAccessControl] = try Self.ownerOnly()
        }
        attributes[kSecPrivateKeyAttrs] = privateHalf
        guard let key = SecKeyCreateRandomKey(attributes as CFDictionary, nil) else { throw .noHardware }
        return key
    }

    func delete() throws(SignerProblem) {
        let status = SecItemDelete(identity as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw .failed }
    }

    /// In the form that every server reads (SPKI).
    static func publicHalf(of key: SecKey) throws(SignerProblem) -> Data {
        guard let publicKey = SecKeyCopyPublicKey(key),
              let raw = SecKeyCopyExternalRepresentation(publicKey, nil) as Data?,
              let readable = try? P256.Signing.PublicKey(x963Representation: raw)
        else { throw .failed }
        return readable.derRepresentation
    }

    private static func isInEnclave(_ key: SecKey) -> Bool {
        let attributes = SecKeyCopyAttributes(key) as? [CFString: Any]
        return attributes?[kSecAttrTokenID] as? String == kSecAttrTokenIDSecureEnclave as String
    }

    /// Usable only after a face or finger that was enrolled when the key was made. The passcode does not count.
    private static func ownerOnly() throws(SignerProblem) -> SecAccessControl {
        guard let access = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, [.privateKeyUsage, .biometryCurrentSet], nil
        ) else { throw .failed }
        return access
    }
}
