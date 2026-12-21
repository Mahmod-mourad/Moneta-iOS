@testable import Auth
import Core
import Foundation
import MonetaNetworking
import Testing

struct RemoteAuthRepositorySignInTests {
    @Test func signsInSavesTheSessionAndReturnsTheProfile() async throws {
        let rig = try RepositoryRig()
        let profile = try await rig.repository.signIn(.demo())
        #expect(profile == Fixtures.layla)
        #expect(try rig.storedPair == TokenPair(accessToken: "access-1", refreshToken: "refresh-1"))
        #expect(rig.bank.requests.compactMap(\.url?.path) == ["/auth/login", "/me"])
    }

    @Test func theSignInRequestCarriesTheCredentialsAndNoToken() async throws {
        let rig = try RepositoryRig()
        _ = try await rig.repository.signIn(.demo())
        let login = try #require(rig.bank.requests(to: "/auth/login").first)
        #expect(login.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(try login.jsonStrings == ["email": "demo@moneta.test", "password": "moneta-demo-pass"])
    }

    @Test func theProfileRequestCarriesTheNewAccessToken() async throws {
        let rig = try RepositoryRig()
        _ = try await rig.repository.signIn(.demo())
        let profile = try #require(rig.bank.requests(to: "/me").first)
        #expect(profile.value(forHTTPHeaderField: "Authorization") == "Bearer access-1")
    }

    @Test func wrongCredentialsLeaveNoSessionAndAskForNoProfile() async throws {
        let rig = try RepositoryRig(.init(loginStatus: 401))
        await #expect(throws: AppError.unauthorized) { try await rig.repository.signIn(.demo()) }
        #expect(rig.bank.requests(to: "/me").isEmpty)
        #expect(try await rig.repository.hasSession() == false)
    }

    @Test(arguments: [
        (status: 429, error: AppError.rateLimited),
        (status: 500, error: .serverUnavailable),
        (status: 503, error: .serverUnavailable),
        (status: 400, error: .validation(field: "request"))
    ])
    func aServerAnswerComesBackAsAnAppError(status: Int, error: AppError) async throws {
        let rig = try RepositoryRig(.init(loginStatus: status))
        await #expect(throws: error) { try await rig.repository.signIn(.demo()) }
        #expect(try rig.storedPair == nil)
    }

    @Test(arguments: [
        (failure: URLError(.notConnectedToInternet), error: AppError.offline),
        (failure: URLError(.timedOut), error: .timeout)
    ])
    func aNetworkFailureComesBackAsAnAppError(failure: URLError, error: AppError) async throws {
        let rig = try RepositoryRig(.init(networkError: failure))
        await #expect(throws: error) { try await rig.repository.signIn(.demo()) }
        #expect(try rig.storedPair == nil)
    }

    @Test func ifTheProfileCannotBeLoadedNoSessionIsLeftBehind() async throws {
        let rig = try RepositoryRig(.init(meStatus: 500))
        await #expect(throws: AppError.serverUnavailable) { try await rig.repository.signIn(.demo()) }
        #expect(try rig.storedPair == nil)
        #expect(try await rig.repository.hasSession() == false)
    }

    @Test func aProfileTheAppCannotReadAlsoLeavesNoSessionBehind() async throws {
        let rig = try RepositoryRig(.init(memberSince: "not-a-date"))
        await #expect(throws: AppError.unknown) { try await rig.repository.signIn(.demo()) }
        #expect(try rig.storedPair == nil)
    }
}
