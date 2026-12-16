// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacTidy",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TidyCore", targets: ["TidyCore"])],
    targets: [
        .target(name: "TidyCore"),
        .executableTarget(name: "MacTidy", dependencies: ["TidyCore"]),
        .testTarget(name: "TidyCoreTests", dependencies: ["TidyCore"]),
    ]
)
