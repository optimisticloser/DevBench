// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BenchKit",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "BenchCore", targets: ["BenchCore"]),
        .executable(name: "devbench", targets: ["devbench"]),
    ],
    targets: [
        .target(name: "BenchCore", linkerSettings: [.linkedLibrary("sqlite3")]),
        .executableTarget(name: "devbench", dependencies: ["BenchCore"]),
        .testTarget(name: "BenchCoreTests", dependencies: ["BenchCore"]),
    ]
)
