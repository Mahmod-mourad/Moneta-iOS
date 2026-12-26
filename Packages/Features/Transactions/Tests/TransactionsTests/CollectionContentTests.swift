import Foundation
import Testing
@testable import Transactions

@MainActor
struct CollectionContentTests {
    /// UIKit stops the app when an id is in the list twice, and the bank decides what a search finds.
    @Test(arguments: [true, false])
    func aRowThatTheBankSendsTwiceIsShownOnce(groupedByDay: Bool) {
        let rows = [row("new", at: 3000), row("twice", at: 2000), row("twice", at: 2000), row("old", at: 10)]
        let content = CollectionContent(
            rows, groupedByDay: groupedByDay, notices: [], footer: nil, calendar: .current
        )
        #expect(content.sections.flatMap(\.ids) == ["new", "twice", "old"])
        #expect(content.rows.count == 3)
    }
}
