@testable import Auth
import Foundation
import Testing

struct UserProfileMapperTests {
    private func dto(memberSince: String = "2023-03-14") -> UserDTO {
        UserDTO(id: "u_1001", email: "demo@moneta.test", displayName: "Layla Hassan", memberSince: memberSince)
    }

    @Test func mapsEveryField() throws {
        let profile = try UserProfileMapper.profile(from: dto())
        #expect(profile.id == "u_1001")
        #expect(profile.email == "demo@moneta.test")
        #expect(profile.displayName == "Layla Hassan")
    }

    @Test func aCalendarDayBecomesMidnightUTCSoTheDeviceTimeZoneCannotMoveIt() throws {
        let profile = try UserProfileMapper.profile(from: dto(memberSince: "2023-03-14"))
        #expect(profile.memberSince == Date(timeIntervalSince1970: 1_678_752_000))
    }

    @Test(arguments: ["", "garbage", "2023-13-40", "2023-02-30", "14/03/2023", "2023-03", "2023-03-14T10:00:00Z"])
    func rejectsAnythingThatIsNotACalendarDay(text: String) {
        #expect(throws: UserProfileMapper.MappingError.self) {
            try UserProfileMapper.profile(from: dto(memberSince: text))
        }
    }

    @Test func decodesTheServerJSON() throws {
        let json = #"{"id":"u_1","email":"a@b.co","displayName":"A","memberSince":"2024-08-02","extra":true}"#
        let decoded = try JSONDecoder().decode(UserDTO.self, from: Data(json.utf8))
        #expect(decoded.memberSince == "2024-08-02")
    }
}
