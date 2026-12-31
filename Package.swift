// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ContextSynapse",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "contextsynapse", targets: ["contextsynapse"]),
        .library(name: "SynapseCore", targets: ["SynapseCore"])
    ],
    targets: [
        // SynapseCore and the contextsynapse CLI are in Swift 6 language mode
        // (data-race safety enforced as errors). The app and tests stay on Swift 5
        // until they are migrated deliberately; tools-version 6.0 would otherwise
        // default every target to Swift 6.
        .target(name: "SynapseCore", path: "Sources/SynapseCore",
                swiftSettings: [.swiftLanguageMode(.v6)]),
        .executableTarget(name: "contextsynapse", dependencies: ["SynapseCore"], path: "Sources/contextsynapse",
                          swiftSettings: [.swiftLanguageMode(.v6)]),
        .testTarget(name: "BayesianConvergenceTests", dependencies: ["SynapseCore"], path: "Tests")
    ],
    swiftLanguageModes: [.v5]
)

// SwiftUI exists only on macOS. Everything else builds and tests on Linux.
#if os(macOS)
package.products.append(.executable(name: "ContextSynapseApp", targets: ["ContextSynapseApp"]))
package.targets.append(
    .executableTarget(name: "ContextSynapseApp", dependencies: ["SynapseCore"], path: "Sources/ContextSynapseApp"))
#endif
