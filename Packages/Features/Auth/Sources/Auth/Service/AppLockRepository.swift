/// Where the "app lock is on" choice is kept (the Keychain, in the Data layer).
protocol AppLockRepository: Sendable {
    func isEnabled() throws -> Bool
    func setEnabled(_ enabled: Bool) throws
}
