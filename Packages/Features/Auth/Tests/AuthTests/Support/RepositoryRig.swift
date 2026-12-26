@testable import Auth
import Core
import Foundation
import MonetaNetworking
import Testing

/// A `RemoteAuthRepository` wired to a fake bank and an in-memory Keychain.
struct RepositoryRig {
    let repository: RemoteAuthRepository
    let bank: FakeBank
    let keychain: InMemoryKeychain

    /// The pair the Keychain holds right now, read the way the app would read it.
    var storedPair: TokenPair? {
        get throws { try KeychainTokenPersistence(keychain: keychain).load() }
    }

    init(
        _ config: FakeBank.Config = .init(), saved: TokenPair? = nil, keychain: InMemoryKeychain = InMemoryKeychain()
    ) throws {
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        configuration.retryPolicy = .none
        if let saved { try KeychainTokenPersistence(keychain: keychain).save(saved) }
        let bank = FakeBank(config)
        self.keychain = keychain
        self.bank = bank
        repository = RemoteAuthRepository(configuration: configuration, transport: bank, keychain: keychain)
    }
}

extension Credentials {
    static func demo() throws -> Credentials {
        try Credentials(email: "demo@moneta.test", password: "moneta-demo-pass")
    }
}

extension URLRequest {
    /// The JSON body as a dictionary of strings. Fails the test when there is no body or it is not that shape.
    var jsonStrings: [String: String] {
        get throws {
            let body = try #require(httpBody)
            return try #require(JSONSerialization.jsonObject(with: body) as? [String: String])
        }
    }
}
