import Foundation

/// Turns the server's profile into the app's ``UserProfile``.
enum UserProfileMapper {
    enum MappingError: Error, Equatable {
        case invalidDate
    }

    static func profile(from dto: UserDTO) throws(MappingError) -> UserProfile {
        let day = try calendarDay(dto.memberSince)
        return UserProfile(id: dto.id, email: dto.email, displayName: dto.displayName, memberSince: day)
    }

    /// Reads exactly `yyyy-MM-dd` and returns midnight UTC, so the device's time zone cannot move
    /// the day. The built-in ISO 8601 parser is not used: it accepts `2023-02-30` and turns it
    /// into March 2, and it ignores a time that follows the day.
    private static func calendarDay(_ text: String) throws(MappingError) -> Date {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts.map(\.count) == [4, 2, 2],
              parts.allSatisfy({ $0.allSatisfy { ("0" ... "9").contains($0) } }),
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { throw .invalidDate }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else {
            throw .invalidDate
        }
        // A day that does not exist, such as February 30, rolls over into the next month. Reject it.
        let back = calendar.dateComponents([.year, .month, .day], from: date)
        guard back.year == year, back.month == month, back.day == day else { throw .invalidDate }
        return date
    }
}
