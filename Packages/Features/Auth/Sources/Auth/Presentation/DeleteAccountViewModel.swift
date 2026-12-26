import Observation

/// State for the sheet that deletes the account. The use case decides, and this shows what it said.
@MainActor
@Observable
final class DeleteAccountViewModel {
    var password = "" {
        didSet { notice = nil }
    }

    private(set) var notice: DeletionNotice?
    private(set) var isDeleting = false

    private let delete: DeleteAccountUseCase
    /// Called once the session is gone. True when the server confirmed that the account is deleted.
    private let onGone: @MainActor (Bool) -> Void

    init(delete: DeleteAccountUseCase, onGone: @escaping @MainActor (Bool) -> Void) {
        self.delete = delete
        self.onGone = onGone
    }

    var canSubmit: Bool { !isDeleting && !password.isEmpty }

    /// A second call while one is running does nothing.
    func submit() async {
        guard canSubmit else { return }
        isDeleting = true
        defer { isDeleting = false }
        notice = nil
        // Only cancellation throws, and then the sheet is gone.
        guard let result = try? await delete.execute(password: password) else { return }
        switch result {
        case .deleted, .sessionEnded:
            password = ""
            onGone(result == .deleted)
        case let .refused(refusal):
            // Changing the password clears the notice, so the notice is set after.
            if refusal == .wrongPassword { password = "" }
            notice = DeletionNotice(refusal)
        case let .failed(error): notice = DeletionNotice(error)
        }
    }

    func reset() { password = "" }
}
