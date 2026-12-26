/// Why the server would not delete the account. Nothing was deleted then.
enum DeletionRefusal: Error, Equatable, Sendable {
    case wrongPassword
    /// Money is still on its way, and deleting the account would lose track of it.
    case transferPending
}
