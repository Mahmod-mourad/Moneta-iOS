import Core
import Foundation
@testable import Moneta
import Testing

@MainActor
struct SavedDataRemovalTests {
    private let root = URL.temporaryDirectory.appending(path: "removal-\(UUID().uuidString)")

    private func exists(_ folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.path)
    }

    @Test func aLogOutWithNobodyElseLeavesNothing() async throws {
        let storage = UserStorage(root: root)
        let old = try storage.directory(for: "old")
        let removal = SavedDataRemoval(storage: storage) { nil }

        try await removal.run { }

        #expect(!exists(old))
    }

    /// The race: someone signs in while the old data is still being erased. Their folder must live.
    @Test func aPersonWhoSignsInDuringTheEraseKeepsTheirFolder() async throws {
        let storage = UserStorage(root: root)
        let old = try storage.directory(for: "old")
        var signedIn: String?
        let removal = SavedDataRemoval(storage: storage) { signedIn }
        var new: URL?

        try await removal.run {
            // This is the wait. The new person signs in, and their folder is made, during it.
            signedIn = "new"
            new = try? storage.directory(for: "new")
        }

        #expect(!exists(old))
        #expect(new.map(exists) == true)
    }

    @Test func theEraseRunsBeforeTheFoldersAreRemoved() async throws {
        let storage = UserStorage(root: root)
        let old = try storage.directory(for: "old")
        var existedDuringErase = false
        let removal = SavedDataRemoval(storage: storage) { nil }

        try await removal.run { existedDuringErase = exists(old) }

        #expect(existedDuringErase, "the caches must be erased while their folder still exists")
        #expect(!exists(old))
    }
}
