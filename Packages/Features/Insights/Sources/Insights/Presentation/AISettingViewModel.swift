import Observation

@MainActor
@Observable
final class AISettingViewModel {
    private(set) var setting: AISetting
    private let manage: ManageAISettingUseCase

    init(manage: ManageAISettingUseCase) {
        self.manage = manage
        setting = manage.load()
    }

    var isOn: Bool { setting.isOn }

    /// The model can become ready, or be turned off for the whole phone, while the app is open.
    func reload() {
        setting = manage.load()
    }

    func setOn(_ isOn: Bool) {
        manage.setOn(isOn)
        reload()
    }
}
