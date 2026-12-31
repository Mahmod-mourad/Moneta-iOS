import XCTest

/// The server of the tests that are not stubbed: the mock bank, or the real backend (`Moneta-Backend`).
///
///     TEST_RUNNER_MOCK_API=1 TEST_RUNNER_SERVER_URL=http://localhost:3100 xcodebuild test ... \
///         MONETA_API_BASE_URL=http://localhost:3100 -only-testing:MonetaUITests/MockAPITransferTests
enum LiveServer {
    private static let chosen = ProcessInfo.processInfo.environment["SERVER_URL"].flatMap(URL.init(string:))

    static let url = chosen ?? URL(string: "http://localhost:3000")!

    static func skipUnlessRunning() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MOCK_API"] == "1", "Needs the mock API: set MOCK_API=1")
    }

    /// Only the mock can be told to fail. The backend has its own tests for that, which stop its services.
    static func skipWithoutFaults() async throws {
        let (_, response) = try await URLSession.shared.data(from: url.appending(path: "debug/faults"))
        try XCTSkipIf((response as? HTTPURLResponse)?.statusCode == 404, "This server cannot fail on purpose")
    }
}
