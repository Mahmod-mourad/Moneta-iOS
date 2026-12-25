/// How a person asked to leave this device.
enum LeaveRequest: String, Sendable {
    case logOut
    case deleteAccount
}

/// Remembers, also after the app was stopped, that a person asked to leave and that their data may still be here.
protocol LeaveNoteRepository: Sendable {
    /// Nil when nobody asked.
    func request() throws -> LeaveRequest?
    func save(_ request: LeaveRequest) throws
    func remove() throws
}
