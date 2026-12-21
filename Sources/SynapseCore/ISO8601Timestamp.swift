import Foundation

/// Internet date-time (RFC 3339 / ISO 8601) timestamps, e.g. `2026-12-14T19:12:35Z`.
///
/// Replaces ad-hoc `ISO8601DateFormatter()` construction at call sites. The
/// string form is persisted (lighthouse, shadow contexts, run logs) and appears
/// in filenames, so it must stay byte-identical to what the legacy formatter
/// produced. `ISO8601TimestampTests` checks both directions against
/// `ISO8601DateFormatter`; two differences were found and are handled below.
public enum ISO8601Timestamp {
    /// UTC, whole seconds, `Z` suffix.
    ///
    /// `Date.ISO8601FormatStyle` truncates fractional seconds, whereas the
    /// legacy formatter rounds to the nearest millisecond first (so `…35.9996`
    /// became `:36`). Rounding to the millisecond here preserves the old output.
    public static func string(from date: Date) -> String {
        let millisecondRounded = Date(timeIntervalSince1970:
            (date.timeIntervalSince1970 * 1000).rounded() / 1000)
        return millisecondRounded.formatted(Date.ISO8601FormatStyle())
    }

    /// Parses the legacy form; nil when malformed.
    ///
    /// Deliberately still backed by `ISO8601DateFormatter`: the modern
    /// `Date.ISO8601FormatStyle` parser accepts fractional seconds and leap
    /// seconds (legacy rejects both) and rejects leading whitespace (legacy
    /// accepts it). Changing what input is accepted is a behavior change, not
    /// a modernization, so it is left for a deliberate decision.
    public static func date(from string: String) -> Date? {
        ISO8601DateFormatter().date(from: string)
    }
}
