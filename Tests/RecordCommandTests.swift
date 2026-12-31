import XCTest
import Foundation
@testable import SynapseCore

// Runs the real CLI binary for the three instrument verbs: --record,
// --export-events and --events-summary. Exit codes are contractual (the git
// hook branches on them), so they are asserted as literal numbers.
//
// Every run gets a throwaway home. CFFIXED_USER_HOME is what redirects storage
// on macOS; HOME alone does not. setUp proves the redirect before any write.
final class RecordCommandTests: XCTestCase {
    private var home: URL!
    private let firstID = "11111111-2222-4333-8444-555555555555"
    private let secondID = "11111111-2222-4333-8444-555555555556"
    private let time = "2026-01-02T03:04:05Z"

    private var ledgerURL: URL {
        home.appendingPathComponent("Library/Application Support/ContextSynapse/users/record-test/events.jsonl")
    }

    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory
            .appendingPathComponent("record-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        // Read-only probe: stop here rather than write to a real ledger.
        let probe = try run(["--events-summary"])
        guard probe.status == 0, probe.out.contains(home.lastPathComponent) else {
            throw SandboxError.notHonoured(probe.out + probe.err)
        }
    }

    override func tearDownWithError() throws {
        if let home { try? FileManager.default.removeItem(at: home) }
    }

    private enum SandboxError: Error { case notHonoured(String) }

    private func run(_ arguments: [String]) throws -> (status: Int32, out: String, err: String) {
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
        let process = Process()
        process.executableURL = repository.appendingPathComponent(".build/debug/contextsynapse")
        process.arguments = ["--user", "record-test"] + arguments
        var environment = ProcessInfo.processInfo.environment
        environment["HOME"] = home.path
        environment["CFFIXED_USER_HOME"] = home.path
        process.environment = environment
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        process.standardInput = FileHandle.nullDevice
        try process.run()
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus,
                String(decoding: outData, as: UTF8.self),
                String(decoding: errData, as: UTF8.self))
    }

    private func storedEvents() throws -> [LedgerEvent] {
        guard FileManager.default.fileExists(atPath: ledgerURL.path) else { return [] }
        return try String(contentsOf: ledgerURL, encoding: .utf8)
            .split(separator: "\n")
            .map { try JSONDecoder().decode(LedgerEvent.self, from: Data($0.utf8)) }
    }

    // MARK: --record

    func testRecordStoresEveryField() throws {
        let result = try run(["--record", "git.commit", "--synapse", "s1", "--repo-token", "ABCDEF",
                              "--changed-files", "3", "--at", time, "--source", "git-hook",
                              "--event-id", firstID])
        XCTAssertEqual(result.status, 0, result.err)
        XCTAssertEqual(result.out, "", "a git hook must stay quiet")
        XCTAssertEqual(try storedEvents(), [
            LedgerEvent(id: firstID, timestamp: time, event: "git.commit", successWeight: 1.0,
                        synapseId: "s1", repoToken: "abcdef", changedFileCount: 3, source: "git-hook")
        ])
    }

    func testRecordAppendsWithoutChangingEarlierLines() throws {
        XCTAssertEqual(try run(["--record", "git.commit", "--at", time, "--event-id", firstID]).status, 0)
        let before = try String(contentsOf: ledgerURL, encoding: .utf8)
        XCTAssertEqual(try run(["--record", "git.commit", "--at", time, "--event-id", secondID]).status, 0)
        let after = try String(contentsOf: ledgerURL, encoding: .utf8)
        XCTAssertTrue(after.hasPrefix(before))
        XCTAssertEqual(try storedEvents().map(\.id), [firstID, secondID])
    }

    func testRetryWithTheSameEventIDStoresOneEvent() throws {
        for _ in 0..<3 {
            XCTAssertEqual(try run(["--record", "git.commit", "--event-id", firstID]).status, 0)
        }
        XCTAssertEqual(try storedEvents().map(\.id), [firstID])
    }

    func testRejectedInputHasItsExitCodeAndStoresNothing() throws {
        let cases: [(arguments: [String], status: Int32)] = [
            (["--record"], 2),
            (["--record", "--synapse", "s1"], 2),
            (["--record", "not.an.event"], 3),
            (["--record", "git.commit", "--synapse", "../escape"], 2),
            (["--record", "git.commit", "--synapse", "a..b"], 2),
            (["--record", "git.commit", "--synapse", "has space"], 2),
            (["--record", "git.commit", "--synapse", String(repeating: "x", count: 129)], 2),
            (["--record", "git.commit", "--repo-token", String(repeating: "a", count: 65)], 2),
            (["--record", "git.commit", "--event-id", "not-a-uuid"], 2),
        ]
        for item in cases {
            let result = try run(item.arguments)
            XCTAssertEqual(result.status, item.status, item.arguments.description)
            XCTAssertFalse(result.err.isEmpty, item.arguments.description)
        }
        XCTAssertEqual(try storedEvents(), [])
    }

    /// Privacy contract: a raw path is refused and never written or echoed.
    func testRawRepositoryPathIsRefusedAndNotRepeated() throws {
        let result = try run(["--record", "git.commit", "--repo-token", "/private/canary-path"])
        XCTAssertEqual(result.status, 2)
        XCTAssertFalse((result.out + result.err).contains("canary"))
        XCTAssertEqual(try storedEvents(), [])
    }

    func testUnwritableLedgerReportsFailure() throws {
        // A directory where the ledger file belongs makes the append fail.
        try FileManager.default.createDirectory(at: ledgerURL, withIntermediateDirectories: true)
        XCTAssertEqual(try run(["--record", "git.commit"]).status, 4)
    }

    /// The hook branches on the exit code, so a broken stderr must not change it.
    func testExitCodeSurvivesAnUnwritableStandardError() throws {
        let cli = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".build/debug/contextsynapse")
        var environment = ProcessInfo.processInfo.environment
        environment["HOME"] = home.path
        environment["CFFIXED_USER_HOME"] = home.path
        for (arguments, status) in [(["--record", "not.an.event"], Int32(3)), (["--record"], 2), (["--user"], 2)] {
            let process = Process()
            process.executableURL = cli
            process.arguments = arguments
            process.environment = environment
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            // Opened for reading only, so every write to it fails.
            process.standardError = try XCTUnwrap(FileHandle(forReadingAtPath: "/dev/null"))
            try process.run()
            process.waitUntilExit()
            XCTAssertEqual(process.terminationReason, .exit, arguments.description)
            XCTAssertEqual(process.terminationStatus, status, arguments.description)
        }
    }

    // MARK: --export-events

    func testExportWritesTheStoredEventsAsCSV() throws {
        XCTAssertEqual(try run(["--record", "git.commit", "--synapse", "s1", "--repo-token", "abc",
                                "--changed-files", "3", "--at", time, "--source", "a,\"b\""]).status, 0)
        XCTAssertEqual(try run(["--record", "git.commit", "--at", time]).status, 0)
        let csv = home.appendingPathComponent("events.csv")
        let result = try run(["--export-events", csv.path])
        XCTAssertEqual(result.status, 0, result.err)
        XCTAssertTrue(result.out.contains("Exported 2 events"), result.out)
        XCTAssertEqual(try String(contentsOf: csv, encoding: .utf8), """
            timestamp,event,success_weight,synapse_id,repo_token,changed_file_count,source
            \(time),git.commit,1.0,s1,abc,3,"a,""b\"""
            \(time),git.commit,1.0,default,,,cli

            """)
    }

    func testExportFailuresHaveTheirExitCodes() throws {
        XCTAssertEqual(try run(["--export-events"]).status, 2)
        let missing = home.appendingPathComponent("no/such/folder/events.csv")
        XCTAssertEqual(try run(["--export-events", missing.path]).status, 4)
    }

    // MARK: --events-summary

    func testSummaryOfAnEmptyLedgerSaysSo() throws {
        let result = try run(["--events-summary"])
        XCTAssertEqual(result.status, 0)
        XCTAssertTrue(result.out.contains("Ledger is empty"), result.out)
    }

    func testSummaryCountsEventsAndReportsDamagedLines() throws {
        XCTAssertEqual(try run(["--record", "git.commit", "--synapse", "s1", "--at", time]).status, 0)
        XCTAssertEqual(try run(["--record", "git.commit", "--synapse", "s2", "--at", time]).status, 0)
        let handle = try FileHandle(forWritingTo: ledgerURL)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("{broken\n".utf8))
        try handle.close()

        let summary = try run(["--events-summary"])
        XCTAssertEqual(summary.status, 0)
        XCTAssertTrue(summary.out.contains("Events: 2 "), summary.out)
        XCTAssertTrue(summary.out.contains("Distinct synapses: 2"), summary.out)
        XCTAssertTrue(summary.out.contains("Malformed lines skipped: 1"), summary.out)

        let export = try run(["--export-events", home.appendingPathComponent("events.csv").path])
        XCTAssertEqual(export.status, 0)
        XCTAssertTrue(export.out.contains("skipped 1 malformed"), export.out)
    }
}
