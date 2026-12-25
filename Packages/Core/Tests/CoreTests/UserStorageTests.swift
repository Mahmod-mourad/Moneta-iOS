import Foundation
import Testing
@testable import Core

struct UserStorageTests {
    let root = URL.temporaryDirectory.appending(path: "UserStorageTests-\(UUID().uuidString)")

    private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    @Test func givesEachPersonTheirOwnFolder() throws {
        let storage = UserStorage(root: root)
        let first = try storage.directory(for: "u_1")
        let second = try storage.directory(for: "u_2")
        #expect(first != second)
        #expect(exists(first) && exists(second))
        #expect(try storage.directory(for: "u_1") == first)
        #expect(!first.path.contains("u_1"))
        try storage.removeAll()
    }

    /// The server has the data. A backup would only be one more place to read it.
    @Test func aPersonsFolderIsLeftOutOfBackups() throws {
        let storage = UserStorage(root: root)
        let folder = try storage.directory(for: "u_1")
        #expect(try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        try storage.removeAll()
    }

    @Test func removesEveryoneElse() throws {
        let storage = UserStorage(root: root)
        let mine = try storage.directory(for: "u_1")
        let other = try storage.directory(for: "u_2")
        #expect(try storage.removeAll(except: "u_1"))
        #expect(try storage.removeAll(except: "u_1") == false)
        #expect(exists(mine))
        #expect(!exists(other))
        try storage.removeAll()
        #expect(!exists(mine))
    }

    @Test func removingWhenNothingWasSavedIsFine() throws {
        #expect(try UserStorage(root: root).removeAll() == false)
    }
}
