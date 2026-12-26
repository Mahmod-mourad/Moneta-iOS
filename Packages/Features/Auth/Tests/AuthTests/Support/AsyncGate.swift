import Foundation
import Testing

/// Holds a caller until a test lets it go. Also used to wait for a condition without hanging.
actor AsyncGate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        isOpen = true
        let released = waiters
        waiters = []
        for waiter in released { waiter.resume() }
    }
}

/// Waits until `condition` is true. It gives up after `timeout` and says so, so a broken test does not hang.
@MainActor
func waitUntil(
    timeout: Duration = .seconds(60), location: SourceLocation = #_sourceLocation, _ condition: @MainActor () -> Bool
) async {
    let deadline = ContinuousClock.now + timeout
    while !condition(), ContinuousClock.now < deadline {
        try? await Task.sleep(for: .milliseconds(1))
    }
    if !condition() { Issue.record("Gave up waiting after \(timeout)", sourceLocation: location) }
}
