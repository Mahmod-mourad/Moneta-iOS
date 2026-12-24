import Foundation

public enum FeatureFlag: String, Sendable, CaseIterable {
    case askMoneta
    case categorySuggestions
}

/// Which optional features are on. A flag that is missing or damaged in the file leaves its feature on,
/// because both features also work on their own and hold no money logic.
public struct FeatureFlags: Equatable, Sendable {
    private var off: Set<FeatureFlag> = []

    public init() {}

    /// - Parameters:
    ///   - json: `{"askMoneta": false}`. Unknown names are ignored, so an older app can read a newer file.
    ///   - arguments: `-flagOff askMoneta` turns one off for a run. Pass none in a release build.
    public init(json: Data?, arguments: [String] = []) {
        let values = json.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any] ?? [:]
        off = Set(FeatureFlag.allCases.filter { values[$0.rawValue] as? Bool == false })
        for (flag, value) in zip(arguments, arguments.dropFirst()) where flag == "-flagOff" {
            if let named = FeatureFlag(rawValue: value) { off.insert(named) }
        }
    }

    public func isOn(_ flag: FeatureFlag) -> Bool { !off.contains(flag) }

    /// With both off, a switch for the on-device model would control nothing.
    public var usesModel: Bool { isOn(.askMoneta) || isOn(.categorySuggestions) }
}
