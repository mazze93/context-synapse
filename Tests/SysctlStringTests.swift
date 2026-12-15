import XCTest
import Foundation
@testable import SynapseCore

// AIEnvironment.sysctlString moved off the deprecated String(cString:) onto
// String(decoding:as:). It must return the same strings: compare against the
// legacy computation for real keys on this machine, plus a missing key.

final class SysctlStringTests: XCTestCase {

    #if canImport(Darwin)
    private func legacy(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }

    func testMatchesLegacyForRealKeys() {
        for key in ["hw.model", "machdep.cpu.brand_string", "kern.osversion", "kern.ostype", "kern.hostname"] {
            XCTAssertEqual(AIEnvironment.sysctlString(key), legacy(key), key)
        }
    }

    func testUnknownKeyIsNil() {
        XCTAssertNil(AIEnvironment.sysctlString("no.such.sysctl.key"))
        XCTAssertNil(legacy("no.such.sysctl.key"))
    }

    func testReturnsNonEmptyForAKeyThatExists() {
        XCTAssertFalse((AIEnvironment.sysctlString("kern.ostype") ?? "").isEmpty)
    }
    #endif
}
