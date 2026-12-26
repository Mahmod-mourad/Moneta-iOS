/// Reads and changes what the person wants to be told.
struct ManageAlertsUseCase: Sendable {
    let memory: any AlertMemory
    let center: any AlertCenter

    func settings() async -> AlertSettings { await memory.settings() }

    func save(_ settings: AlertSettings) async throws { try await memory.save(settings) }

    func permission() async -> AlertPermission { await center.permission() }

    /// Call only when the person asked for alerts: the system asks once and never again (ADR 028).
    func turnOn() async -> AlertPermission { await center.askForPermission() }
}
