import OSLog

/// One place to create loggers, so the subsystem is the same everywhere.
public enum AppLogger {
    public static func make(category: String) -> Logger {
        Logger(subsystem: "com.moneta.app", category: category)
    }
}
