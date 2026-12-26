import Foundation
import MetricKit
import Testing
@testable import Observability

// MetricKit's classes have no public initialiser with values, so the tests override what is read.
private let secret = "Alex Example DE89370400440532013000 1,250.00 EUR"

private final class Crash: MXCrashDiagnostic, @unchecked Sendable {
    private let number: Int?
    init(_ number: Int?) { self.number = number; super.init() }
    required init?(coder: NSCoder) { nil }
    override var signal: NSNumber? { number.map { NSNumber(value: $0) } }
    override var terminationReason: String? { secret }
    override var virtualMemoryRegionInfo: String? { secret }
    override var applicationVersion: String { "1.1.0" }
}

private final class Hang: MXHangDiagnostic, @unchecked Sendable {
    private let seconds: Double
    init(_ seconds: Double) { self.seconds = seconds; super.init() }
    required init?(coder: NSCoder) { nil }
    override var hangDuration: Measurement<UnitDuration> { .init(value: seconds, unit: .seconds) }
    override var applicationVersion: String { "1.1.0" }
}

private final class Diagnostics: MXDiagnosticPayload, @unchecked Sendable {
    override var timeStampBegin: Date { Date(timeIntervalSince1970: 0) }
    override var timeStampEnd: Date { Date(timeIntervalSince1970: 86400) }
    override var crashDiagnostics: [MXCrashDiagnostic]? { [Crash(5), Crash(5), Crash(nil)] }
    override var hangDiagnostics: [MXHangDiagnostic]? { [Hang(0.4), Hang(2.5)] }
    override var cpuExceptionDiagnostics: [MXCPUExceptionDiagnostic]? { [MXCPUExceptionDiagnostic()] }
    override var diskWriteExceptionDiagnostics: [MXDiskWriteExceptionDiagnostic]? {
        [MXDiskWriteExceptionDiagnostic(), MXDiskWriteExceptionDiagnostic()]
    }
}

private final class Bucket: MXHistogramBucket<UnitDuration>, @unchecked Sendable {
    private let end: Double
    private let count: Int
    init(_ end: Double, _ count: Int) { (self.end, self.count) = (end, count); super.init() }
    required init?(coder: NSCoder) { nil }
    override var bucketEnd: Measurement<UnitDuration> { .init(value: end, unit: .milliseconds) }
    override var bucketCount: Int { count }
}

private final class Histogram: MXHistogram<UnitDuration>, @unchecked Sendable {
    override var bucketEnumerator: NSEnumerator {
        ([Bucket(900, 1), Bucket(300, 2), Bucket(500, 4)] as NSArray).objectEnumerator()
    }
}

private final class Launches: MXAppLaunchMetric, @unchecked Sendable {
    override var histogrammedTimeToFirstDraw: MXHistogram<UnitDuration> { Histogram() }
}

private final class Memory: MXMemoryMetric, @unchecked Sendable {
    override var peakMemoryUsage: Measurement<UnitInformationStorage> { .init(value: 97_000, unit: .kilobytes) }
}

private final class Hangs: MXAppResponsivenessMetric, @unchecked Sendable {
    override var histogrammedApplicationHangTime: MXHistogram<UnitDuration> { Histogram() }
}

// Each number is a different power of two, so a sum shows exactly which ones are in it.
private final class Foreground: MXForegroundExitData, @unchecked Sendable {
    override var cumulativeNormalAppExitCount: Int { 1 }
    override var cumulativeMemoryResourceLimitExitCount: Int { 2 }
    override var cumulativeBadAccessExitCount: Int { 4 }
    override var cumulativeAbnormalExitCount: Int { 8 }
    override var cumulativeIllegalInstructionExitCount: Int { 16 }
    override var cumulativeAppWatchdogExitCount: Int { 32 }
}

private final class Background: MXBackgroundExitData, @unchecked Sendable {
    override var cumulativeNormalAppExitCount: Int { 1 }
    override var cumulativeMemoryPressureExitCount: Int { 2 }
    override var cumulativeMemoryResourceLimitExitCount: Int { 4 }
    override var cumulativeCPUResourceLimitExitCount: Int { 8 }
    override var cumulativeBadAccessExitCount: Int { 16 }
    override var cumulativeAbnormalExitCount: Int { 32 }
    override var cumulativeIllegalInstructionExitCount: Int { 64 }
    override var cumulativeAppWatchdogExitCount: Int { 128 }
    override var cumulativeSuspendedWithLockedFileExitCount: Int { 256 }
    override var cumulativeBackgroundTaskAssertionTimeoutExitCount: Int { 512 }
}

private final class Exits: MXAppExitMetric, @unchecked Sendable {
    override var foregroundExitData: MXForegroundExitData { Foreground() }
    override var backgroundExitData: MXBackgroundExitData { Background() }
}

private final class Metrics: MXMetricPayload, @unchecked Sendable {
    override var timeStampBegin: Date { Date(timeIntervalSince1970: 0) }
    override var timeStampEnd: Date { Date(timeIntervalSince1970: 86400) }
    override var latestApplicationVersion: String { "1.1.0" }
    override var applicationLaunchMetrics: MXAppLaunchMetric? { Launches() }
    override var memoryMetrics: MXMemoryMetric? { Memory() }
    override var applicationResponsivenessMetrics: MXAppResponsivenessMetric? { Hangs() }
    override var applicationExitMetrics: MXAppExitMetric? { Exits() }
}

struct HealthReportTests {
    @Test func aCrashIsCountedBySignalAndItsTextIsLeftBehind() async throws {
        let folder = temporaryFolder()
        let store = HealthReportStore(folder: folder)
        let report = HealthReport(Diagnostics())
        #expect(report.crashesBySignal == [5: 2, 0: 1])
        #expect(report.crashes == 3)
        #expect(report.hangs == 2)
        #expect(report.longestHangMilliseconds == 2500)
        #expect(report.cpuExceptions == 1)
        #expect(report.diskWriteExceptions == 2)
        await store.add([report])
        let file = try String(contentsOf: folder.appending(path: "health.json"), encoding: .utf8)
        #expect(file.contains("crashesBySignal"))
        for part in secret.split(separator: " ") { #expect(!file.contains(part), "\(part) was written down") }
    }

    @Test func launchesAndMemoryAreSummed() {
        let report = HealthReport(Metrics())
        #expect(report.launches == 7)
        #expect(report.medianLaunchMilliseconds == 500)
        #expect(report.peakMemoryMegabytes == 97)
        #expect(report.appVersion == "1.1.0")
        #expect(report.crashes == 0)
        #expect(report.hangs == 7)
        #expect(report.longestHangMilliseconds == 900)
    }

    /// Normal exits, and memory pressure in the background, are not problems.
    @Test func onlyAbnormalExitsAreCounted() {
        let report = HealthReport(Metrics())
        #expect(report.abnormalForegroundExits == 2 + 4 + 8 + 16 + 32)
        #expect(report.abnormalBackgroundExits == 1024 - 1 - 1 - 2)
    }

    @Test func theNewestReportsAreKeptAndSurviveARestart() async {
        let folder = temporaryFolder()
        let reports = (0..<35).map { day in
            let start = Date(timeIntervalSince1970: Double(day) * 86400)
            return HealthReport(begin: start, end: start.addingTimeInterval(86400))
        }
        await HealthReportStore(folder: folder).add(reports.reversed())
        let kept = await HealthReportStore(folder: folder).all()
        #expect(kept == Array(reports.suffix(30)))
    }

    @Test func theListenerSavesWhatMetricKitDelivers() async throws {
        let store = HealthReportStore(folder: temporaryFolder())
        MetricKitListener(store: store).didReceive([Diagnostics()])
        for _ in 0..<200 where await store.all().isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        #expect(await store.all().map(\.crashes) == [3])
    }
}
