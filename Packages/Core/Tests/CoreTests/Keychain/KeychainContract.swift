import Core
import Foundation
import Testing

/// The behaviour every `KeychainStoring` must have. The real Keychain and the in-memory fake
/// both run these, so the fake cannot drift away from the real thing. Only public API is used,
/// because `MonetaTests` compiles this same file (see `project.yml`).
enum KeychainContract {
    static func missingKeyReadsAsNil(_ store: some KeychainStoring) throws {
        #expect(try store.data(for: "missing") == nil)
    }

    static func roundTrip(_ store: some KeychainStoring) throws {
        let secret = Data("access-token-value".utf8)
        try store.set(secret, for: "session")
        #expect(try store.data(for: "session") == secret)
    }

    static func writingAgainReplacesTheValue(_ store: some KeychainStoring) throws {
        try store.set(Data("first".utf8), for: "session")
        try store.set(Data("second".utf8), for: "session")
        #expect(try store.data(for: "session") == Data("second".utf8))
    }

    static func removeDeletesTheValue(_ store: some KeychainStoring) throws {
        try store.set(Data("x".utf8), for: "session")
        try store.remove("session")
        #expect(try store.data(for: "session") == nil)
    }

    static func removingAMissingKeyIsNotAnError(_ store: some KeychainStoring) throws {
        try store.remove("never-written")
        try store.remove("never-written")
    }

    static func keysAreIndependent(_ store: some KeychainStoring) throws {
        try store.set(Data("a".utf8), for: "one")
        try store.set(Data("b".utf8), for: "two")
        try store.remove("one")
        #expect(try store.data(for: "one") == nil)
        #expect(try store.data(for: "two") == Data("b".utf8))
    }

    static func largeValuesSurvive(_ store: some KeychainStoring) throws {
        let blob = Data((0 ..< 8192).map { UInt8($0 % 251) })
        try store.set(blob, for: "blob")
        #expect(try store.data(for: "blob") == blob)
    }

    /// Twenty writers hit one key at the same time. None may fail, and the result is one of
    /// the written values, never a mix.
    static func concurrentWritesAllSucceed(_ store: some KeychainStoring) async throws {
        let written = try await withThrowingTaskGroup(of: UInt8.self) { group in
            for index in 0 ..< 20 {
                group.addTask {
                    let value = UInt8(index)
                    try store.set(Data([value]), for: "race")
                    return value
                }
            }
            var values: Set<UInt8> = []
            for try await value in group { values.insert(value) }
            return values
        }
        #expect(written.count == 20)
        let final = try #require(try store.data(for: "race"))
        #expect(final.count == 1)
        #expect(written.contains(final[0]))
    }
}
