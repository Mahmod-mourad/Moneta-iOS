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

    private var changes = 0
    private var saving: Task<Void, Never>?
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
        changes += 1
        let (current, earlier) = (changes, saving)
        // One after the other, or an older choice could be written last. A wheel makes many, and only the last counts.
        let task = Task {
            await earlier?.value
            guard current == changes else { return }
            await save()
            await onChange()
        }
        saving = task
        await task.value
    }

    private func save() async {
        let current = changes
        do {
            try await manage.save(settings)
            saveFailed = false
        } catch {
            let kept = await manage.settings()
            saveFailed = true
            failedSaves += 1
            // Not over a choice that was made meanwhile, which is saved next.
            if current == changes { settings = kept }
        }
    }
}
