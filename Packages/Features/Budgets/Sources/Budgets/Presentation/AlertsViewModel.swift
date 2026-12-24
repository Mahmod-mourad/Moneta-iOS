import Foundation
import Observation

/// The alert choices, and whether the phone allows alerts at all.
@MainActor
@Observable
final class AlertsViewModel {
    private(set) var settings = AlertSettings()
    /// Nil until it is known, so that no card shows up and goes away again.
    private(set) var permission: AlertPermission?
    private(set) var saveFailed = false
    private(set) var failedSaves = 0

    private let manage: ManageAlertsUseCase
    /// Something changed that may make an alert due.
    private let onChange: () async -> Void

    init(manage: ManageAlertsUseCase, onChange: @escaping () async -> Void) {
        self.manage = manage
        self.onChange = onChange
    }

    /// Also when the app comes back: the person may have been in the iOS Settings app.
    func load() async {
        settings = await manage.settings()
        permission = await manage.permission()
    }

    func turnOn() async {
        permission = await manage.turnOn()
        await onChange()
    }

    func set<Value>(_ choice: WritableKeyPath<AlertSettings, Value>, to value: Value) async {
        // The switch moves at once, and back if it could not be saved.
        settings[keyPath: choice] = value
        do {
            try await manage.save(settings)
            saveFailed = false
        } catch {
            settings = await manage.settings()
            saveFailed = true
            failedSaves += 1
        }
        await onChange()
    }
}
