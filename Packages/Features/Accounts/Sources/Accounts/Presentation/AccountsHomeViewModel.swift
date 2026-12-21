import Core
import Observation

/// Why what is on screen may not be current.
enum AccountsNotice: Equatable {
    case offline
    case serverUnreachable
    case refreshFailed
}

@MainActor
@Observable
final class AccountsHomeViewModel {
    private(set) var overview: AccountsOverview?
    /// Set when the last refresh failed. Saved accounts, if any, stay on screen.
    private(set) var failure: AppError?
    private(set) var isOnline = true

    private let loadAccounts: LoadAccountsUseCase
    private let connectivity: any ConnectivityMonitoring
    /// Only the newest load may change the screen.
    private var generation = 0

    init(loadAccounts: LoadAccountsUseCase, connectivity: any ConnectivityMonitoring) {
        self.loadAccounts = loadAccounts
        self.connectivity = connectivity
    }

    var notice: AccountsNotice? {
        if !isOnline { return .offline }
        switch failure {
        case nil: return nil
        case .offline, .timeout, .serverUnavailable: return .serverUnreachable
        default: return .refreshFailed
        }
    }

    func load() async {
        generation += 1
        let current = generation
        do {
            for try await next in loadAccounts.execute() where current == generation {
                overview = next
            }
            if current == generation, !Task.isCancelled { failure = nil }
        } catch is CancellationError {
            return
        } catch {
            if current == generation { failure = error as? AppError ?? .unknown }
        }
    }

    /// Loads again when the network comes back. Runs until its task is cancelled.
    func watchConnectivity() async {
        for await online in connectivity.updates() {
            let cameBack = online && !isOnline
            isOnline = online
            if cameBack { await load() }
        }
    }
}
