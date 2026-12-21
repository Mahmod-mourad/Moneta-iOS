@testable import Core
import Foundation
import Testing

struct InMemoryKeychainTests {
    @Test func missingKeyReadsAsNil() throws { try KeychainContract.missingKeyReadsAsNil(InMemoryKeychain()) }
    @Test func roundTrip() throws { try KeychainContract.roundTrip(InMemoryKeychain()) }
    @Test func writingAgainReplacesTheValue() throws {
        try KeychainContract.writingAgainReplacesTheValue(InMemoryKeychain())
    }

    @Test func removeDeletesTheValue() throws { try KeychainContract.removeDeletesTheValue(InMemoryKeychain()) }
    @Test func removingAMissingKeyIsNotAnError() throws {
        try KeychainContract.removingAMissingKeyIsNotAnError(InMemoryKeychain())
    }

    @Test func keysAreIndependent() throws { try KeychainContract.keysAreIndependent(InMemoryKeychain()) }
    @Test func largeValuesSurvive() throws { try KeychainContract.largeValuesSurvive(InMemoryKeychain()) }
    @Test func concurrentWritesAllSucceed() async throws {
        try await KeychainContract.concurrentWritesAllSucceed(InMemoryKeychain())
    }

    @Test func twoInstancesDoNotShareData() throws {
        let first = InMemoryKeychain()
        let second = InMemoryKeychain()
        try first.set(Data("x".utf8), for: "session")
        #expect(try second.data(for: "session") == nil)
    }
}
