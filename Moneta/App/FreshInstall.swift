import Core
import Foundation

/// iOS deletes the files of an app together with it, and keeps what it saved in the Keychain. Without this, whoever
/// installs the app again on the same phone is signed in as the last person (ADR 006).
enum FreshInstall {
    /// Call it before anything reads the Keychain.
    ///
    /// - Parameters:
    ///   - folder: The app's own folder. It is only missing when this install was never used. A flag in `UserDefaults`
    ///     would be missing too before the first unlock after a restart, and then a signed-in person would be signed out.
    ///   - forget: Removes what is in the Keychain.
    static func prepare(
        folder: URL = .applicationSupportDirectory.appending(path: "Moneta"), forget: () throws -> Void
    ) {
        let manager = FileManager.default
        guard !manager.fileExists(atPath: folder.path) else { return }
        do {
            try forget()
            // Last, so that it is tried again at the next start if the Keychain failed.
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            AppLogger.make(category: "app").error("What an earlier install left behind could not be removed")
        }
    }
}
