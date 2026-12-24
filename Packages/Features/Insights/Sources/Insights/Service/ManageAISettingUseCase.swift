struct AISetting: Equatable, Sendable {
    let isOn: Bool
    /// Whether this device can run the model at all.
    let status: ModelStatus
}

struct ManageAISettingUseCase: Sendable {
    let repository: any AISettingRepository
    let model: any ModelInterpreter

    func load() -> AISetting {
        AISetting(isOn: repository.isOn, status: model.status(for: ""))
    }

    func setOn(_ isOn: Bool) {
        repository.setOn(isOn)
    }
}
