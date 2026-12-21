/// Lets the app learn that the server ended the session, so it can go back to the sign-in screen.
struct ObserveSessionExpiryUseCase {
    let repository: any AuthRepository

    /// One value each time the session ends and cannot be renewed.
    func execute() -> AsyncStream<Void> {
        repository.sessionExpirations()
    }
}
