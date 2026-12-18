// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacTidy",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TidyCore", targets: ["TidyCore"])],
    targets: [
        .target(name: "TidyCore"),
        // The illustration library: Roly and the module objects. No app logic.
        .target(name: "TidyArt"),
        .executableTarget(name: "MacTidy", dependencies: ["TidyCore", "TidyArt"]),
        // Renders the whole illustration library to PNG for review; not part of the app bundle.
        .executableTarget(name: "ArtSheet", dependencies: ["TidyArt"]),
        .testTarget(name: "TidyCoreTests", dependencies: ["TidyCore"]),
        .testTarget(name: "TidyArtTests", dependencies: ["TidyArt"]),
    ]
)
