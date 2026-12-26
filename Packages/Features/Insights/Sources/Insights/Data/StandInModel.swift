#if DEBUG
    import Foundation

    /// Replaces Apple's model in UI tests, whose state a test cannot choose. Needs `-uiTesting` as well.
    /// `-standInModel <available|deviceNotEligible|turnedOff|notReady|slow>`
    enum StandInModel: String {
        case available, deviceNotEligible, turnedOff, notReady, slow

        static func requested(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> StandInModel? {
            guard arguments.contains("-uiTesting"), let flag = arguments.firstIndex(of: "-standInModel"),
                  arguments.indices.contains(flag + 1) else { return nil }
            return StandInModel(rawValue: arguments[flag + 1])
        }

        /// `-standInSaveFails` makes accepting a suggestion fail.
        static func failsToSave(_ arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
            arguments.contains("-uiTesting") && arguments.contains("-standInSaveFails")
        }
    }

    extension StandInModel: ModelInterpreter {
        func status(for question: String) -> ModelStatus {
            switch self {
            case .deviceNotEligible: .deviceNotEligible
            case .turnedOff: .turnedOff
            case .notReady: .notReady
            case .available, .slow: OnDeviceInterpreter.isArabic(question) ? .languageUnsupported : .available
            }
        }

        func categories(in question: String) async throws -> [String]? {
            if self == .slow { try await Task.sleep(for: .seconds(60)) }
            return ["Rent"]
        }
    }

    extension StandInModel: ModelCategorizer {
        func category(for merchant: String) async throws -> String? { self == .available ? "Dining" : nil }
    }
#endif
