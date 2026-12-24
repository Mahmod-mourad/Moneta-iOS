import Core
import Foundation
@testable import Receipts
import Testing

/// Run with TEST_RUNNER_RECEIPT_MEMORY=1. The numbers are in `docs/performance.md`.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["RECEIPT_MEMORY"] != nil))
struct MemoryTests {
    /// What the system counts against the app, in megabytes.
    private static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }

    /// Ten photos of 48 megapixels, read and kept one after the other, as a person would add them.
    @Test func tenReceiptsDoNotPileUp() async throws {
        let photo = try Pictures.jpeg(width: 8064, height: 6048)
        let store = LocalReceiptsRepository(folder: nil)
        let read = ReadReceiptUseCase(
            images: ImagePreparer(), recognizer: VisionTextRecognizer(),
            parser: ReceiptParser(calendar: ReceiptFixture.calendar), now: { Date() }
        )
        var after: [Double] = [Self.footprint()]
        for number in 1...10 {
            let draft = try await read.execute(photo)
            let receipt = Receipt(id: UUID(), transactionID: nil, details: ReceiptDetails(), addedAt: Date())
            try await store.add(receipt, jpeg: draft.jpeg)
            _ = try await store.image(receipt.id, pixels: 300)
            after.append(Self.footprint())
            print("RECEIPT-MEMORY|\(number)|\(after[number].formatted(.number.precision(.fractionLength(1))))")
        }
        print("RECEIPT-MEMORY|before|\(after[0].formatted(.number.precision(.fractionLength(1))))")
        // The first ones load the recognizer. After that it has to stay flat: one photo decoded in full is 186 MB.
        #expect(after[10] - after[3] < 30)
        await store.erase()
    }
}
