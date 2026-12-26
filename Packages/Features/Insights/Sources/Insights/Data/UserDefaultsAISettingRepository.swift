import Foundation

/// Keeps the choice in `UserDefaults`. It is not sensitive, and it belongs to the phone, not the person.
struct UserDefaultsAISettingRepository: AISettingRepository {
    static let key = "insights.aiTurnedOff"
    nonisolated(unsafe) let defaults: UserDefaults // justified: Apple documents UserDefaults as thread-safe

    var isOn: Bool { !defaults.bool(forKey: Self.key) }

    func setOn(_ isOn: Bool) {
        defaults.set(!isOn, forKey: Self.key)
    }
}
