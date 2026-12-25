#if DEBUG
    import Core
    import Foundation
    import Synchronization

    /// A device with a scripted owner, so UI tests can turn the lock on and then meet the lock
    /// screen. By default the first check passes (turning the lock on), the second is cancelled
    /// (the prompt that opens with the lock screen), and every later one passes (the Unlock button).
    final class UITestingDeviceOwner: DeviceOwnerAuthenticating {
        private let scenario: UITestingScenario
        private let checks = Mutex(0)

        init(scenario: UITestingScenario = .standard) {
            self.scenario = scenario
        }

        func availability() -> DeviceOwnerAvailability {
            scenario == .noPasscode ? .noPasscode : .available(.faceID)
        }

        func authenticate(reason _: String) async -> DeviceOwnerResult {
            let number = checks.withLock { count in
                count += 1
                return count
            }
            switch scenario {
            case .ownerAlwaysPasses: return .success
            case .ownerAlwaysFails: return .failure(.failed)
            case .ownerFailsAfterSetup: return number == 1 ? .success : .failure(.failed)
            case .ownerUnavailableAfterSetup: return number == 1 ? .success : .failure(.unavailable)
            default: return number == 2 ? .failure(.cancelled) : .success
            }
        }
    }

    /// An in-memory Keychain that can be told to fail, for the error states of the account section.
    final class UITestingKeychain: KeychainStoring {
        private let scenario: UITestingScenario
        private let storage = InMemoryKeychain()

        init(scenario: UITestingScenario) {
            self.scenario = scenario
        }

        func data(for key: String) throws -> Data? {
            try fail(when: scenario == .lockUnreadable && key == KeychainAppLockRepository.defaultKey)
            return try storage.data(for: key)
        }

        func set(_ data: Data, for key: String) throws {
            try fail(when: scenario == .lockSaveFails && key == KeychainAppLockRepository.defaultKey)
            try storage.set(data, for: key)
        }

        func remove(_ key: String) throws {
            try fail(when: scenario == .logoutFails && key == KeychainTokenPersistence.defaultKey)
            try storage.remove(key)
        }

        private func fail(when condition: Bool) throws {
            if condition { throw KeychainError.interactionNotAllowed }
        }
    }
#endif
