import Foundation
import MetricKit

extension HealthReport {
    init(_ payload: MXMetricPayload) {
        self.init(begin: payload.timeStampBegin, end: payload.timeStampEnd)
        appVersion = payload.latestApplicationVersion
        if let histogram = payload.applicationLaunchMetrics?.histogrammedTimeToFirstDraw {
            let buckets = Self.buckets(histogram)
            launches = buckets.reduce(0) { $0 + $1.count }
            medianLaunchMilliseconds = Self.median(buckets)
        }
        if let histogram = payload.applicationResponsivenessMetrics?.histogrammedApplicationHangTime {
            let buckets = Self.buckets(histogram)
            hangs = buckets.reduce(0) { $0 + $1.count }
            longestHangMilliseconds = buckets.last?.end
        }
        peakMemoryMegabytes = (payload.memoryMetrics?.peakMemoryUsage.converted(to: .megabytes).value).map { Int($0) }
        if let exits = payload.applicationExitMetrics {
            abnormalForegroundExits = Self.abnormal(exits.foregroundExitData)
            abnormalBackgroundExits = Self.abnormal(exits.backgroundExitData)
        }
    }

    init(_ payload: MXDiagnosticPayload) {
        self.init(begin: payload.timeStampBegin, end: payload.timeStampEnd)
        let found = payload.crashDiagnostics ?? []
        appVersion = found.first?.applicationVersion ?? payload.hangDiagnostics?.first?.applicationVersion
        crashesBySignal = Dictionary(found.map { ($0.signal?.intValue ?? 0, 1) }, uniquingKeysWith: +)
        let hangTimes = (payload.hangDiagnostics ?? []).map { Self.milliseconds($0.hangDuration) }
        hangs = hangTimes.count
        longestHangMilliseconds = hangTimes.max()
        cpuExceptions = payload.cpuExceptionDiagnostics?.count ?? 0
        diskWriteExceptions = payload.diskWriteExceptionDiagnostics?.count ?? 0
    }

    private struct Bucket {
        let end: Int
        let count: Int

        var isUsed: Bool { count >= 1 }
    }

    private static func milliseconds(_ time: Measurement<UnitDuration>) -> Int {
        Int(time.converted(to: .milliseconds).value.rounded())
    }

    private static func buckets(_ histogram: MXHistogram<UnitDuration>) -> [Bucket] {
        histogram.bucketEnumerator.compactMap { $0 as? MXHistogramBucket<UnitDuration> }
            .map { Bucket(end: milliseconds($0.bucketEnd), count: $0.bucketCount) }
            .filter(\.isUsed)
            .sorted { $0.end < $1.end }
    }

    private static func median(_ buckets: [Bucket]) -> Int? {
        let total = buckets.reduce(0) { $0 + $1.count }
        var seen = 0
        return buckets.first { bucket in
            seen += bucket.count
            return seen * 2 >= total
        }?.end
    }

    private static func abnormal(_ exits: MXForegroundExitData) -> Int {
        Int(exits.cumulativeMemoryResourceLimitExitCount + exits.cumulativeBadAccessExitCount
            + exits.cumulativeAbnormalExitCount + exits.cumulativeIllegalInstructionExitCount
            + exits.cumulativeAppWatchdogExitCount)
    }

    /// Memory pressure is left out: iOS ends idle background apps that way all the time.
    private static func abnormal(_ exits: MXBackgroundExitData) -> Int {
        Int(exits.cumulativeMemoryResourceLimitExitCount + exits.cumulativeCPUResourceLimitExitCount
            + exits.cumulativeBadAccessExitCount + exits.cumulativeAbnormalExitCount
            + exits.cumulativeIllegalInstructionExitCount + exits.cumulativeAppWatchdogExitCount
            + exits.cumulativeSuspendedWithLockedFileExitCount
            + exits.cumulativeBackgroundTaskAssertionTimeoutExitCount)
    }
}
