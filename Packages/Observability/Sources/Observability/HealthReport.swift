import Foundation

/// What is kept from one MetricKit delivery: counts, sizes and times. Call stacks, exception messages and
/// termination texts are left behind, because an exception message can quote data (ADR 024).
public struct HealthReport: Codable, Equatable, Sendable {
    public var begin: Date
    public var end: Date
    public var appVersion: String?
    public var launches = 0
    /// The upper edge of the histogram bucket that holds the median launch.
    public var medianLaunchMilliseconds: Int?
    public var hangs = 0
    public var longestHangMilliseconds: Int?
    public var peakMemoryMegabytes: Int?
    /// Exits that were not the normal kind, in the foreground and in the background.
    public var abnormalForegroundExits = 0
    public var abnormalBackgroundExits = 0
    /// Crashes by signal number, for example 5 for a Swift runtime failure. 0 when the signal is unknown.
    public var crashesBySignal: [Int: Int] = [:]
    public var cpuExceptions = 0
    public var diskWriteExceptions = 0

    public init(begin: Date, end: Date) {
        self.begin = begin
        self.end = end
    }

    public var crashes: Int { crashesBySignal.values.reduce(0, +) }
}

/// Keeps the newest reports in one file on the phone.
public actor HealthReportStore {
    static let reportsKept = 30
    private let file: JSONFile<[HealthReport]>
    private var reports: [HealthReport]

    public init(folder: URL) {
        file = JSONFile(url: folder.appending(path: "health.json"))
        reports = file.read() ?? []
    }

    public func add(_ new: [HealthReport]) {
        guard !new.isEmpty else { return }
        reports = Array((reports + new).sorted { $0.end < $1.end }.suffix(Self.reportsKept))
        file.write(reports)
    }

    public func all() -> [HealthReport] { reports }
}
