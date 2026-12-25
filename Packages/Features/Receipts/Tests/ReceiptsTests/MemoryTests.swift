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

    /// The most memory that was used while `work` ran, above what was there before.
    private static func peak(during work: @Sendable () async throws -> Void) async rethrows -> Double {
        let start = footprint()
        let watch = Task.detached {
            var most = start
            while !Task.isCancelled {
                most = max(most, footprint())
                try? await Task.sleep(for: .milliseconds(2))
            }
            return most
        }
        try await work()
        watch.cancel()
        return await watch.value - start
    }

    /// A PNG has to be unpacked line by line, and one that is all white is a small file at any size.
    @Test(arguments: [(8064, 6048), (14000, 14000)]) func aLargePNG(width: Int, height: Int) async throws {
        let png = try Pictures.png(width: width, height: height)
        let peak = await Self.peak { _ = try? await ImagePreparer().prepare(png) }
        print("RECEIPT-MEMORY|png \(width)x\(height), \(png.count / 1024) KB|\(Int(peak))")
        let photo = try Pictures.jpeg(width: 8064, height: 6048)
        let usual = await Self.peak { _ = try? await ImagePreparer().prepare(photo) }
        print("RECEIPT-MEMORY|jpeg 8064x6048|\(Int(usual))")
        // Unpacked in full, the larger one would be 748 MB.
        #expect(peak < 200)
    }

    /// The scanner hands over any number of pages. Each is made small before the next one is asked for.
    @Test(arguments: [1, 10, 24]) func scannedPagesDoNotPileUp(count: Int) async throws {
        let pages = ScannedPages(count: count) { _ in Pictures.decoded(width: 3000, height: 4000) }
        let peak = await Self.peak { _ = try? await ReceiptPages.jpeg(pages) }
        print("RECEIPT-MEMORY|\(count) pages of 3000x4000|\(Int(peak))")
        // One page is 46 MB. All 24 in full would be more than 1,000.
        #expect(peak < 250)
    }

    /// Ten photos of 48 megapixels, read and kept one after the other, as a person would add them.
    @Test func tenReceiptsDoNotPileUp() async throws {
        let photo = try Pictures.jpeg(width: 8064, height: 6048)
        let store = LocalReceiptsRepository(folder: .newFolder())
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
