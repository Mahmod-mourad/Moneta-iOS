import Foundation
import Testing
@testable import Transfers

struct TransferLinkTests {
    private func link(_ text: String) -> TransferLink? { URL(string: text).flatMap { TransferLink($0) } }

    @Test(arguments: ["trf_00001", "trf_0b2f6c1e-1111-4222-8333-444455556666"])
    func aLinkOfTheBankOpens(id: String) {
        #expect(link("moneta://transfers/\(id)")?.id == id)
        #expect(TransferLink(userInfo: ["link": "moneta://transfers/\(id)"])?.id == id)
    }

    @Test(arguments: [
        "https://transfers/trf_1", "moneta://budgets/trf_1", "moneta://transfers", "moneta://transfers/",
        "moneta://transfers/trf_", "moneta://transfers/acc_main", "moneta://transfers/trf_1/cancel",
        "moneta://transfers/trf_1?amount=5", "moneta://transfers/trf_1#x", "moneta://me@transfers/trf_1",
        "moneta://transfers:80/trf_1", "moneta://transfers/trf_..%2F..%2Fme", "moneta://transfers/trf_%D9%A1",
        "moneta://transfers/trf_" + String(repeating: "1", count: 65)
    ])
    func everythingElseIsIgnored(text: String) {
        #expect(link(text) == nil)
    }

    @Test func aNotificationWithoutALinkOfOursIsIgnored() {
        #expect(TransferLink(userInfo: [:]) == nil)
        #expect(TransferLink(userInfo: ["link": 5]) == nil)
    }
}
