// swift-tools-version: 6.0
// SlipboxCore: the slip-box's types and rules (handover sections 4 and 5). Foundation only, no UI,
// so it builds and tests on any Swift toolchain, including Linux, and drops into the iOS app unchanged.
import PackageDescription

let package = Package(
    name: "SlipboxCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SlipboxCore", targets: ["SlipboxCore"])],
    targets: [
        .target(name: "SlipboxCore"),
        .testTarget(name: "SlipboxCoreTests", dependencies: ["SlipboxCore"], resources: [.copy("Fixtures")])
    ]
)
