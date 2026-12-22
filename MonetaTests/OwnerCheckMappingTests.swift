import Auth
import Testing
import Transfers

@testable import Moneta

/// The step between Face ID and a transfer. If a failed or unavailable check ever mapped to
/// `passed`, money would move without the owner. Each answer is checked by itself.
struct OwnerCheckMappingTests {
    @Test(arguments: [
        (DeviceOwnerCheck.passed, OwnerCheckResult.passed),
        (.cancelled, .cancelled),
        (.failed, .failed),
        (.unavailable, .unavailable)
    ])
    func eachAnswerKeepsItsMeaning(check: DeviceOwnerCheck, expected: OwnerCheckResult) {
        #expect(OwnerCheckResult(check) == expected)
    }

    @Test(arguments: [DeviceOwnerCheck.cancelled, .failed, .unavailable])
    func nothingButPassedPasses(check: DeviceOwnerCheck) {
        #expect(OwnerCheckResult(check) != .passed)
    }
}
