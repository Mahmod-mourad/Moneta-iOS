import Foundation
@testable import MonetaNetworking
import Testing

struct TokenPairTests {
    private let pair = TokenPair(accessToken: "secret-access-value", refreshToken: "secret-refresh-value")

    @Test func descriptionsNeverShowTheTokens() {
        for text in [pair.description, pair.debugDescription, "\(pair)", String(reflecting: pair)] {
            #expect(!text.contains("secret"))
        }
    }

    @Test func dumpShowsNoFields() {
        var output = ""
        dump(pair, to: &output)
        #expect(!output.contains("secret"))
    }

    @Test func roundTripsThroughJSON() throws {
        let data = try JSONEncoder().encode(pair)
        #expect(try JSONDecoder().decode(TokenPair.self, from: data) == pair)
    }

    @Test func decodesTheServerAnswerAndIgnoresExtraKeys() throws {
        let json = #"{"accessToken":"a","refreshToken":"r","expiresIn":120,"tokenType":"Bearer"}"#
        let decoded = try JSONDecoder().decode(TokenPair.self, from: Data(json.utf8))
        #expect(decoded == TokenPair(accessToken: "a", refreshToken: "r"))
    }
}
