import XCTest
import Foundation

// appendingPathComponent(_:) -> appending(component:) / appending(components:)
//
// These paths feed file APIs (.path) and, in one place, URL equality, so the
// modern calls must produce the same filesystem path as the old ones for every
// name shape the code can build: spaces, colons (breadcrumb/run-log names),
// percent, hash, question mark, Unicode, dots. Compared against real temp
// directories (existing / missing / with and without a trailing slash), since
// the legacy API may consult the filesystem for the trailing slash.

final class URLAppendingTests: XCTestCase {

    private let names = [
        "config.json", "profile.json", "lighthouse.json", "session.json", "logs", "users", "contexts",
        "Application Support", "Library", "default", "Default", "DEFAULT",
        "run-2026-12-14T19:12:35Z.json", "breadcrumb-2026-12-14T19:12:35Z.txt", "ai-benchmark-2026-12-14T19:12:35Z.json",
        "a b", " leading", "trailing ", "100%", "a%20b", "50%25", "hash#tag", "what?", "semi;colon", "a&b=c", "plus+sign",
        "café", "cafe\u{0301}", "日本語", "🙂", ".hidden", "dots..in..name", "trail.", "a\u{7f}b", "UUID-1B4E28BA-2FA1-11D2-883F-B9A761BDE3FB",
        String(repeating: "x", count: 200),
    ]

    private func makeBases() throws -> [(String, URL)] {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("URLAppendingTests-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? fm.removeItem(at: root) }
        let existing = root.appendingPathComponent("existing dir")
        try fm.createDirectory(at: existing, withIntermediateDirectories: true)
        let existingFile = root.appendingPathComponent("a file.json")
        try Data("{}".utf8).write(to: existingFile)
        return [
            ("existing dir", existing),
            ("existing dir, trailing slash", URL(fileURLWithPath: existing.path + "/")),
            ("existing dir, isDirectory:true", URL(fileURLWithPath: existing.path, isDirectory: true)),
            ("missing dir", root.appendingPathComponent("missing")),
            ("missing dir, isDirectory:true", URL(fileURLWithPath: root.path + "/missing", isDirectory: true)),
            ("root only", root),
        ]
    }

    func testSingleComponentPathMatchesLegacy() throws {
        var diffs: [String] = []
        for (label, base) in try makeBases() {
            for name in names {
                let old = base.appendingPathComponent(name)
                let new = base.appending(component: name)
                if old.path != new.path { diffs.append("PATH [\(label)] \(name.debugDescription): old=\(old.path) new=\(new.path)") }
            }
        }
        XCTAssertTrue(diffs.isEmpty, "\(diffs.count) path differences:\n" + diffs.prefix(12).joined(separator: "\n"))
    }

    func testSingleComponentIdentityMatchesLegacy() throws {
        // Informational strictness: URL equality / absoluteString / directory flag.
        var diffs: [String] = []
        for (label, base) in try makeBases() {
            for name in names {
                let old = base.appendingPathComponent(name)
                let new = base.appending(component: name)
                if old != new { diffs.append("EQ   [\(label)] \(name.debugDescription): old=\(old.absoluteString) new=\(new.absoluteString)") }
                else if old.hasDirectoryPath != new.hasDirectoryPath { diffs.append("DIR  [\(label)] \(name.debugDescription)") }
            }
        }
        XCTAssertTrue(diffs.isEmpty, "\(diffs.count) identity differences:\n" + diffs.prefix(12).joined(separator: "\n"))
    }

    func testTwoComponentChainMatchesLegacy() throws {
        var diffs: [String] = []
        for (label, base) in try makeBases() {
            let old = base.appendingPathComponent("Library").appendingPathComponent("Application Support")
            let new = base.appending(components: "Library", "Application Support")
            if old.path != new.path { diffs.append("[\(label)] old=\(old.path) new=\(new.path)") }
        }
        XCTAssertTrue(diffs.isEmpty, diffs.joined(separator: "\n"))
    }

    func testDeletingLastComponentRoundTrips() throws {
        // main.swift derives ledgerDirectory via logDir.deletingLastPathComponent().
        var diffs: [String] = []
        for (label, base) in try makeBases() {
            for name in ["logs", "a b", "run-2026-12-14T19:12:35Z.json"] {
                let old = base.appendingPathComponent(name).deletingLastPathComponent()
                let new = base.appending(component: name).deletingLastPathComponent()
                if old.path != new.path { diffs.append("[\(label)] \(name): old=\(old.path) new=\(new.path)") }
            }
        }
        XCTAssertTrue(diffs.isEmpty, diffs.joined(separator: "\n"))
    }

    func testSeparatorsAndTraversalBehaveLikeLegacy() {
        // appending(component:) does NOT sanitize "/" or ".." on this SDK: the
        // resulting path is identical to the legacy call. So switching APIs
        // neither adds nor removes traversal protection; UserStorage.validate
        // (rejects "/", "\\", ":" and names with no alphanumerics) remains the
        // only guard and must not be relaxed on the assumption the URL API helps.
        let base = URL(fileURLWithPath: "/tmp/base", isDirectory: true)
        for name in ["a/b", "../x", "..", "a\\b", "./y"] {
            XCTAssertEqual(base.appending(component: name).path,
                           base.appendingPathComponent(name).path, "\(name.debugDescription)")
        }
    }
}
