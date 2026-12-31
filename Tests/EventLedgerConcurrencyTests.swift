import XCTest
import Foundation
@testable import SynapseCore

// Separate processes recording at once must not overwrite each other (#74).
// This runs the real CLI because each git hook is its own process.
final class EventLedgerConcurrencyTests: XCTestCase {
    func testSimultaneousRecordsAreAllStored() throws {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("ledger-race-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let cli = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".build/debug/contextsynapse")
        var environment = ProcessInfo.processInfo.environment
        environment["HOME"] = home.path
        environment["CFFIXED_USER_HOME"] = home.path

        func start(_ id: String) throws -> Process {
            let process = Process()
            process.executableURL = cli
            process.arguments = ["--user", "race", "--record", "git.commit", "--event-id", id]
            process.environment = environment
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            return process
        }

        var expected: Set<String> = []
        for _ in 0..<50 {
            let ids = [UUID().uuidString, UUID().uuidString]
            let writers = try ids.map(start)
            for writer in writers {
                writer.waitUntilExit()
                XCTAssertEqual(writer.terminationStatus, 0)
            }
            expected.formUnion(ids)
        }

        let ledger = try EventLedger(directory: home.appendingPathComponent(
            "Library/Application Support/ContextSynapse/users/race"))
        let (events, skipped) = ledger.readAll()
        XCTAssertEqual(skipped, 0)
        XCTAssertEqual(events.count, expected.count)
        XCTAssertEqual(Set(events.map(\.id)), expected)
    }

    /// A write cut short must cost one event, not the next one as well.
    func testEventAfterAnUnfinishedLineIsStillReadable() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("ledger-partial-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let ledger = try EventLedger(directory: folder)
        func event(_ id: String) -> LedgerEvent {
            LedgerEvent(id: id, timestamp: "2026-01-02T03:04:05Z", event: "git.commit",
                        successWeight: 1, synapseId: "s", source: "test")
        }
        try ledger.append(event("a"))
        let whole = try Data(contentsOf: ledger.fileURL)
        try (whole + whole.prefix(20)).write(to: ledger.fileURL)
        try ledger.append(event("b"))
        try ledger.append(event("c"))
        let (events, skipped) = ledger.readAll()
        XCTAssertEqual(events.map(\.id), ["a", "b", "c"])
        XCTAssertEqual(skipped, 1)
    }
}
