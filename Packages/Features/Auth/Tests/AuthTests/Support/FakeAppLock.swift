@testable import Auth
import Core
import Synchronization

struct FakeStorageFailure: Error {}

/// An `AppLockRepository` in memory that can be told to fail.
final class FakeAppLockRepository: AppLockRepository {
    private struct State {
        var enabled: Bool
        var failReads = false
        var failWrites = false
        var writes: [Bool] = []
    }

    private let state: Mutex<State>

    init(enabled: Bool = false) {
        state = Mutex(State(enabled: enabled))
    }

    var enabled: Bool { state.withLock { $0.enabled } }
    var writes: [Bool] { state.withLock { $0.writes } }

    func failReads(_ fail: Bool = true) {
        state.withLock { $0.failReads = fail }
    }

    func failWrites(_ fail: Bool = true) {
        state.withLock { $0.failWrites = fail }
    }

    func isEnabled() throws -> Bool {
        try state.withLock { state in
            if state.failReads { throw FakeStorageFailure() }
            return state.enabled
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        try state.withLock { state in
            if state.failWrites { throw FakeStorageFailure() }
            state.enabled = enabled
            state.writes.append(enabled)
        }
    }
}

/// A `DeviceOwnerAuthenticating` that answers with what the test says, and remembers the prompts.
final class FakeDeviceOwner: DeviceOwnerAuthenticating {
    private struct State {
        var availability: DeviceOwnerAvailability
        var result: DeviceOwnerResult
        var reasons: [String] = []
    }

    private let state: Mutex<State>

    init(
        availability: DeviceOwnerAvailability = .available(.faceID),
        result: DeviceOwnerResult = .success
    ) {
        state = Mutex(State(availability: availability, result: result))
    }

    var reasons: [String] { state.withLock { $0.reasons } }

    func availability() -> DeviceOwnerAvailability {
        state.withLock { $0.availability }
    }

    func authenticate(reason: String) async -> DeviceOwnerResult {
        state.withLock { state in
            state.reasons.append(reason)
            return state.result
        }
    }
}

/// A `DeviceOwnerAuthenticating` that holds the prompt open until a test lets it go.
final class GatedDeviceOwner: DeviceOwnerAuthenticating {
    private let gate: AsyncGate
    private let count = Mutex(0)

    init(gate: AsyncGate) {
        self.gate = gate
    }

    var prompts: Int { count.withLock { $0 } }

    func availability() -> DeviceOwnerAvailability { .available(.faceID) }

    func authenticate(reason _: String) async -> DeviceOwnerResult {
        count.withLock { $0 += 1 }
        await gate.wait()
        return .success
    }
}

extension RestoreSessionUseCase {
    /// For someone who did not ask to leave.
    init(repository: any AuthRepository) {
        self.init(repository: repository, leave: .fake())
    }
}

extension LeaveUseCase {
    static func fake() -> LeaveUseCase {
        LeaveUseCase(notes: KeychainLeaveNoteRepository(keychain: InMemoryKeychain()), lock: FakeAppLockRepository())
    }
}
