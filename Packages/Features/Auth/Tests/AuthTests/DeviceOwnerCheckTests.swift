import Core
import Foundation
import Testing

@testable import Auth

/// `makeDeviceOwnerCheck` is what a transfer asks before it moves money. Only a real success may
/// say `passed`, and a device that cannot check must say `unavailable` without showing a prompt.
@MainActor
struct DeviceOwnerCheckTests {
    private func check(
        availability: DeviceOwnerAvailability = .available(.faceID),
        result: DeviceOwnerResult = .success
    ) -> (check: @Sendable (String) async -> DeviceOwnerCheck, owner: FakeDeviceOwner) {
        let owner = FakeDeviceOwner(availability: availability, result: result)
        let module = AuthModule(configuration: AuthConfiguration(
            baseURL: URL(string: "https://bank.example")!,
            keychain: InMemoryKeychain(),
            transport: FakeBank(),
            deviceOwner: owner
        ))
        return (module.makeDeviceOwnerCheck(), owner)
    }

    @Test(arguments: [
        (DeviceOwnerResult.success, DeviceOwnerCheck.passed),
        (.failure(.cancelled), .cancelled),
        (.failure(.failed), .failed),
        (.failure(.noPasscode), .unavailable),
        (.failure(.unavailable), .unavailable)
    ])
    func eachAnswerIsMappedByItself(result: DeviceOwnerResult, expected: DeviceOwnerCheck) async {
        let rig = check(result: result)
        #expect(await rig.check("Send €10") == expected)
    }

    @Test(arguments: [DeviceOwnerAvailability.noPasscode, .unavailable])
    func aDeviceThatCannotCheckAnswersUnavailableAndShowsNoPrompt(availability: DeviceOwnerAvailability) async {
        let rig = check(availability: availability)
        #expect(await rig.check("Send €10") == .unavailable)
        #expect(rig.owner.reasons.isEmpty)
    }

    @Test func theReasonReachesThePrompt() async {
        let rig = check()
        _ = await rig.check("Send €10 to Alex")
        #expect(rig.owner.reasons == ["Send €10 to Alex"])
    }
}
