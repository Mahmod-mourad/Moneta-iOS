import Core
import Foundation

/// Keeps the note next to the session it is about.
struct KeychainLeaveNoteRepository: LeaveNoteRepository {
    static let key = "leave.requested"

    let keychain: any KeychainStoring

    func request() throws -> LeaveRequest? {
        try keychain.data(for: Self.key)
            .flatMap { String(bytes: $0, encoding: .utf8) }
            .flatMap(LeaveRequest.init(rawValue:))
    }

    func save(_ request: LeaveRequest) throws {
        try keychain.set(Data(request.rawValue.utf8), for: Self.key)
    }

    func remove() throws {
        try keychain.remove(Self.key)
    }
}
