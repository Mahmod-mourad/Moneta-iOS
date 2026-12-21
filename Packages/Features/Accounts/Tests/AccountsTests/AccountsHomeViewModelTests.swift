import Core
import Foundation
import Synchronization
import Testing
@testable import Accounts

private final class SwitchableRepository: AccountsRepository {
    let saved = Mutex<AccountsSnapshot?>(nil)
    let fresh = Mutex<Result<AccountsSnapshot, AppError>>(.failure(.offline))

    func cached() async -> AccountsSnapshot? { saved.withLock { $0 } }
    func refresh() async throws -> AccountsSnapshot { try fresh.withLock { $0 }.get() }
}

private struct FixedConnectivity: ConnectivityMonitoring {
    let values: [Bool]

    func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            values.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
}

@MainActor
struct AccountsHomeViewModelTests {
    private let repository = SwitchableRepository()
    private let snapshot = AccountsSnapshot(accounts: [account("a", "1.00")], updatedAt: Date(timeIntervalSince1970: 1))

    private func viewModel(network: [Bool] = []) -> AccountsHomeViewModel {
        AccountsHomeViewModel(
            loadAccounts: LoadAccountsUseCase(repository: repository),
            connectivity: FixedConnectivity(values: network)
        )
    }

    @Test func aFreshLoadHasNoNotice() async {
        repository.fresh.withLock { $0 = .success(snapshot) }
        let viewModel = viewModel()
        await viewModel.load()
        #expect(viewModel.overview?.accounts == snapshot.accounts)
        #expect(viewModel.notice == nil)
    }

    @Test func nothingSavedAndNoServerIsAnError() async {
        let viewModel = viewModel()
        await viewModel.load()
        #expect(viewModel.overview == nil)
        #expect(viewModel.failure == .offline)
    }

    @Test(arguments: [
        (error: AppError.offline, notice: AccountsNotice.serverUnreachable),
        (error: .serverUnavailable, notice: .serverUnreachable),
        (error: .unknown, notice: .refreshFailed)
    ])
    func savedAccountsStayWithANotice(error: AppError, notice: AccountsNotice) async {
        repository.saved.withLock { $0 = snapshot }
        repository.fresh.withLock { $0 = .failure(error) }
        let viewModel = viewModel()
        await viewModel.load()
        #expect(viewModel.overview != nil)
        #expect(viewModel.notice == notice)
    }

    @Test func aLaterSuccessClearsTheNotice() async {
        let viewModel = viewModel()
        await viewModel.load()
        repository.fresh.withLock { $0 = .success(snapshot) }
        await viewModel.load()
        #expect(viewModel.failure == nil)
    }

    @Test func comingBackOnlineLoadsAgain() async {
        repository.fresh.withLock { $0 = .success(snapshot) }
        let viewModel = viewModel(network: [false, true])
        await viewModel.watchConnectivity()
        #expect(viewModel.isOnline)
        #expect(viewModel.overview != nil)
    }

    @Test func noNetworkSaysOffline() async {
        let viewModel = viewModel(network: [false])
        await viewModel.watchConnectivity()
        #expect(viewModel.notice == .offline)
    }
}
