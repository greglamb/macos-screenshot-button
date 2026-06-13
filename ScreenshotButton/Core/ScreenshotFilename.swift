import Foundation

enum ScreenshotFilename {
    // DateFormatter (not Date.FormatStyle) is intentional here: the
    // filename-safe `yyyy-MM-dd-HH-mm-ss` pattern with dash separators
    // isn't cleanly expressible via FormatStyle (default separators
    // include `/` and `:`). Cached as a static to avoid allocating per
    // call; `en_US_POSIX` locks the digits to ASCII regardless of the
    // user's locale.
    // Sharing one instance across callers is sound: NSDateFormatter is
    // documented thread-safe on macOS 10.9+ (hence Sendable in the SDK),
    // and this one is configured once and never mutated afterwards.
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        f.timeZone = .current
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    static func make(at date: Date) -> String {
        "ScreenshotButton-\(formatter.string(from: date)).png"
    }
}
