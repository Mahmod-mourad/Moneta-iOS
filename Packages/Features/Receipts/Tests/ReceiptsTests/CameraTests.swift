import AVFoundation
@testable import Receipts
import Testing

@MainActor
struct CameraTests {
    /// The permission as the system remembers it, and what the person answers.
    @MainActor
    private final class Permission {
        var status: AVAuthorizationStatus
        var questions = 0
        let answer: Bool
        init(_ status: AVAuthorizationStatus, answer: Bool = false) { (self.status, self.answer) = (status, answer) }

        func model(isSupported: Bool = true) -> CameraViewModel {
            CameraViewModel(isSupported: isSupported, status: { self.status }, ask: {
                self.questions += 1
                self.status = self.answer ? .authorized : .denied
                return self.answer
            })
        }
    }

    @Test func itAsksOnlyWhenTheScannerIsOpened() async {
        let permission = Permission(.notDetermined, answer: true)
        let model = permission.model()
        #expect(model.state == .ready && permission.questions == 0)
        await model.open()
        #expect(model.isShown && permission.questions == 1)
    }

    @Test func aRefusalIsSaidAndTheScannerStaysClosed() async {
        let permission = Permission(.notDetermined)
        let model = permission.model()
        await model.open()
        #expect(model.state == .denied && !model.isShown)
        await model.open()
        #expect(permission.questions == 1, "iOS asks once, so the app must not wait for a second question")
    }

    @Test func aPermissionGivenInSettingsIsNoticed() async {
        let permission = Permission(.denied)
        let model = permission.model()
        #expect(model.state == .denied)
        permission.status = .authorized
        await model.open()
        #expect(model.state == .ready && model.isShown)
    }

    @Test func aDeviceWithoutACameraNeverOpensIt() async {
        let permission = Permission(.authorized)
        let model = permission.model(isSupported: false)
        await model.open()
        #expect(model.state == .missing && !model.isShown && permission.questions == 0)
    }

    @Test func restrictedByAParentIsLikeRefused() { #expect(Permission(.restricted).model().state == .denied) }
}
