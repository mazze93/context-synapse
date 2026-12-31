import XCTest
@testable import SynapseCore

extension XCTestCase {
    /// A core that stores its data in a temporary folder, removed after the
    /// test. Without the override, tests write to the real Application Support.
    func temporaryCore(_ label: String) -> SynapseCore {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ContextSynapseTests_\(label)_\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return SynapseCore(baseOverride: root)
    }
}
