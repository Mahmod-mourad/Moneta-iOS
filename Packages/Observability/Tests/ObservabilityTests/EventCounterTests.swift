import Foundation
import Testing
@testable import Observability

func temporaryFolder() -> URL { URL.temporaryDirectory.appending(path: "observability-\(UUID().uuidString)") }

struct EventCounterTests {
    private let day = Date(timeIntervalSince1970: 1_798_070_400) // 2026-12-24 00:00 GMT

    /// The whole file, compared with the closed list of names. Anything else in it fails.
    @Test func theFileHoldsOnlyDaysKnownNamesAndCounts() async throws {
        let folder = temporaryFolder()
        let counter = EventCounter(folder: folder) { [day] in day }
        for event in AnalyticsEvent.allCases { await counter.record(event) }
        let data = try Data(contentsOf: folder.appending(path: "events.json"))
        let file = try #require(try JSONSerialization.jsonObject(with: data) as? [String: [String: Int]])
        #expect(Array(file.keys) == ["2026-12-24"])
        #expect(Set(file["2026-12-24", default: [:]].keys) == Set(AnalyticsEvent.allCases.map(\.name)))
        #expect(file["2026-12-24"]?.values.allSatisfy { $0 == 1 } == true)
    }

    @Test func everyNameIsDifferentAndPlain() {
        let names = AnalyticsEvent.allCases.map(\.name)
        #expect(Set(names).count == names.count)
        #expect(names.allSatisfy { $0.allSatisfy { $0.isLetter || $0 == "." } })
    }

    @Test func countsSurviveARestartAndClearRemovesThem() async {
        let folder = temporaryFolder()
        let first = EventCounter(folder: folder) { [day] in day }
        await first.record(.sessionOpened)
        await first.record(.sessionOpened)
        let second = EventCounter(folder: folder)
        #expect(await second.all() == ["2026-12-24": ["sessionOpened": 2]])
        await second.clear()
        #expect(await EventCounter(folder: folder).all().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "events.json").path))
    }

    @Test func onlyTheLastTwoWeeksAreKept() async {
        let folder = temporaryFolder()
        for offset in 0..<20 {
            let counter = EventCounter(folder: folder) { [day] in day.addingTimeInterval(Double(offset) * 86400) }
            await counter.record(.sessionOpened)
        }
        let days = await EventCounter(folder: folder).all().keys.sorted()
        #expect(days.count == 14)
        #expect(days.last == "2027-01-12")
    }

    @Test func aDayWithoutEventsStillCountsTowardsTheTwoWeeks() async {
        let folder = temporaryFolder()
        for offset in [0, 17, 30] {
            let counter = EventCounter(folder: folder) { [day] in day.addingTimeInterval(Double(offset) * 86400) }
            await counter.record(.sessionOpened)
        }
        #expect(await EventCounter(folder: folder).all().keys.sorted() == ["2027-01-10", "2027-01-23"])
    }

    @Test func theFolderIsLeftOutOfBackups() async throws {
        let folder = temporaryFolder()
        await EventCounter(folder: folder).record(.sessionOpened)
        #expect(try folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    }

    @Test func aDamagedFileCountsAsEmpty() async throws {
        let folder = temporaryFolder()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appending(path: "events.json"))
        let counter = EventCounter(folder: folder) { [day] in day }
        await counter.record(.sessionOpened)
        #expect(await counter.all() == ["2026-12-24": ["sessionOpened": 1]])
    }
}

struct FeatureFlagsTests {
    @Test(arguments: [nil, "", "[]", "not json", #"{"askMoneta": "no"}"#, #"{"somethingNew": false}"#] as [String?])
    func aMissingDamagedOrUnknownValueLeavesEverythingOn(json: String?) {
        let flags = FeatureFlags(json: json.map { Data($0.utf8) })
        #expect(FeatureFlag.allCases.allSatisfy(flags.isOn))
    }

    @Test func aFlagTurnsOffOnlyItsOwnFeature() {
        let flags = FeatureFlags(json: Data(#"{"askMoneta": false, "categorySuggestions": true}"#.utf8))
        #expect(!flags.isOn(.askMoneta))
        #expect(flags.isOn(.categorySuggestions))
    }

    @Test func aLaunchArgumentTurnsOneOff() {
        let flags = FeatureFlags(json: nil, arguments: ["app", "-flagOff", "categorySuggestions", "-flagOff"])
        #expect(!flags.isOn(.categorySuggestions))
        #expect(flags.isOn(.askMoneta))
    }
}
