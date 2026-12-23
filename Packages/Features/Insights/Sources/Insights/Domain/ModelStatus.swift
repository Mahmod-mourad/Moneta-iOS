/// Whether the on-device model can be used, and if not, why.
enum ModelStatus: Equatable, Sendable {
    case available
    case deviceNotEligible
    case turnedOff
    case notReady
    case languageUnsupported
}
