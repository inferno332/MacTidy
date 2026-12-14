// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MacTidy",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "TidyCore"),
        .executableTarget(name: "MacTidy", dependencies: ["TidyCore"]),
        .testTarget(name: "TidyCoreTests", dependencies: ["TidyCore"]),
    ]
)
