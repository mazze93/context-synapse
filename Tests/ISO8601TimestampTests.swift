import XCTest
import Foundation
@testable import SynapseCore

// ISO8601Timestamp must match the legacy ISO8601DateFormatter exactly: the
// string is persisted and used in filenames. Formatting is compared over many
// dates; parsing over edge cases where the two APIs could plausibly disagree.

final class ISO8601TimestampTests: XCTestCase {

    private func legacyString(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }
    private func legacyDate(_ s: String) -> Date? { ISO8601DateFormatter().date(from: s) }

    func testFormattingMatchesLegacyOverManyDates() {
        var rng = SystemRandomNumberGenerator()
        var mismatches: [String] = []
        // 1970 .. 2100, with fractional seconds (Date() carries them).
        for _ in 0..<20_000 {
            let t = Double.random(in: 0..<4_102_444_800, using: &rng)
            let d = Date(timeIntervalSince1970: t)
            let old = legacyString(d), new = ISO8601Timestamp.string(from: d)
            if old != new { mismatches.append("\(t): legacy=\(old) new=\(new)") }
        }
        // Boundaries: epoch, leap day, year ends, sub-second edges around a second.
        let fixed: [Double] = [0, 951_782_400, 1_709_164_800, 946_684_799.999, 946_684_800, 4_102_444_799.5,
                               1_700_000_000.4999, 1_700_000_000.5, 1_700_000_000.9999999]
        for t in fixed {
            let d = Date(timeIntervalSince1970: t)
            let old = legacyString(d), new = ISO8601Timestamp.string(from: d)
            if old != new { mismatches.append("\(t): legacy=\(old) new=\(new)") }
        }
        XCTAssertTrue(mismatches.isEmpty, "formatting differs:\n" + mismatches.prefix(10).joined(separator: "\n"))
    }

    /// Random sampling almost never lands on a rounding boundary, so sweep the
    /// fractional values around every millisecond edge explicitly.
    func testFormattingMatchesLegacyAtMillisecondRoundingBoundaries() {
        var mismatches: [String] = []
        let fractions: [Double] = [0, 0.0004, 0.0004999, 0.0005, 0.0005001, 0.4995, 0.5, 0.5005,
                                   0.9994, 0.9994999, 0.9995, 0.9995001, 0.9999, 0.9999999, 0.999999999]
        for second in stride(from: 1_700_000_000.0, to: 1_700_003_000.0, by: 1.0) {
            for fraction in fractions {
                let d = Date(timeIntervalSince1970: second + fraction)
                let old = legacyString(d), new = ISO8601Timestamp.string(from: d)
                if old != new { mismatches.append("\(second + fraction): legacy=\(old) new=\(new)") }
            }
        }
        // Pre-epoch and far-future values too.
        for t in [-1.0, -0.0006, -86_400.9996, 253_402_300_799.0, 4_102_444_799.9996] {
            let d = Date(timeIntervalSince1970: t)
            let old = legacyString(d), new = ISO8601Timestamp.string(from: d)
            if old != new { mismatches.append("\(t): legacy=\(old) new=\(new)") }
        }
        XCTAssertTrue(mismatches.isEmpty,
                      "\(mismatches.count) mismatches:\n" + mismatches.prefix(10).joined(separator: "\n"))
    }

    func testParsingMatchesLegacyOnEdgeCases() {
        let cases = [
            "2026-12-14T19:12:35Z", "2026-12-14T19:12:35+05:00", "2026-12-14T19:12:35-08:00",
            "2026-12-14T19:12:35.123Z", "2026-12-14T19:12:35z", "2026-12-14t19:12:35Z",
            "2026-12-14T19:12:35", "2026-12-14", "2026-12-14T19:12Z", "2026-02-30T00:00:00Z",
            "2026-13-01T00:00:00Z", "2026-12-14T24:00:00Z", "2026-12-14T23:59:60Z",
            "0000-01-01T00:00:00Z", "9999-12-31T23:59:59Z", "", " 2026-12-14T19:12:35Z",
            "2026-12-14T19:12:35Z ", "2026-12-14 19:12:35Z", "20261214T191235Z", "not a date",
            "2026-12-14T19:12:35+0500", "2026-12-14T19:12:35+05", "1999-12-31T23:59:59Z",
        ]
        var diffs: [String] = []
        for s in cases {
            let old = legacyDate(s), new = ISO8601Timestamp.date(from: s)
            if old != new { diffs.append("\"\(s)\": legacy=\(String(describing: old)) new=\(String(describing: new))") }
        }
        XCTAssertTrue(diffs.isEmpty, "parsing differs:\n" + diffs.joined(separator: "\n"))
    }

    func testRoundTripOfOwnOutput() {
        let d = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(ISO8601Timestamp.date(from: ISO8601Timestamp.string(from: d)), d)
    }
}
