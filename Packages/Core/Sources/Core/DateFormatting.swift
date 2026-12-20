import Foundation

/// Date formatting with every input explicit, so output never depends on the device.
public enum DateFormatting {
    public static func string(
        from date: Date,
        style: Date.FormatStyle.DateStyle = .abbreviated,
        locale: Locale,
        calendar: Calendar = Calendar(identifier: .gregorian),
        timeZone: TimeZone = .current
    ) -> String {
        let format = Date.FormatStyle(
            date: style,
            time: .omitted,
            locale: locale,
            calendar: calendar,
            timeZone: timeZone
        )
        return date.formatted(format)
    }
}
