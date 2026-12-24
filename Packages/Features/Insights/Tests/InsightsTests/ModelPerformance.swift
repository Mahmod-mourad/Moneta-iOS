import Foundation
import Testing
@testable import Insights

/// A measurement, run by hand with `TEST_RUNNER_MODEL_PERF=1`. The model runs in a system process, so the
/// memory here is only what the app's own process gains.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MODEL_PERF"] != nil))
struct ModelPerformance {
    private static func footprintMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return status == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : .nan
    }

    private func measure(_ name: String, _ work: () async throws -> String) async {
        let before = Self.footprintMB()
        var times: [Double] = []
        var errors = 0
        for _ in 0..<7 {
            let start = ContinuousClock.now
            let answer = try? await work()
            let time = ContinuousClock.now - start
            times.append(time / .seconds(1))
            errors += answer == nil ? 1 : 0
            if times.count < 3 { print("PERF \(name) said \(answer ?? "error")") }
        }
        let later = times.dropFirst().sorted()
        let text = [times[0], later[later.count / 2], later[later.count - 1]]
            .map { $0.formatted(.number.precision(.fractionLength(2))) }
        let gained = (Self.footprintMB() - before).formatted(.number.precision(.fractionLength(1)))
        print("PERF \(name): first \(text[0]) s, median of 6 \(text[1]) s, slowest \(text[2]) s")
        print("PERF \(name): app +\(gained) MB, errors \(errors)")
    }

    @Test func report() async {
        print("PERF status \(OnDeviceInterpreter().status(for: ""))")
        await measure("question") {
            String(describing: try await OnDeviceInterpreter().categories(in: "what did my flat cost me"))
        }
        await measure("category") {
            String(describing: try await OnDeviceCategorizer().category(for: "Blue Bottle Coffee"))
        }
        let parser = RulesQuestionParser(context: context)
        let start = ContinuousClock.now
        for _ in 0..<1000 { _ = parser.parse("how much did I spend on food last month") }
        print("PERF rules: \((ContinuousClock.now - start) / 1000) per question")
    }
}
