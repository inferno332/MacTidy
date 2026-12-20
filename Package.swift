// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacTidy",
    platforms: [.macOS(.v14)],
    products: [.library(name: "TidyCore", targets: ["TidyCore"])],
    // Sparkle updates MacTidy itself from the appcast on GitHub.
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0")],
    targets: [
        .target(name: "TidyCore"),
        // The illustration library: Roly and the module objects. No app logic.
        .target(name: "TidyArt", resources: [.copy("Pixel")]),
        .executableTarget(name: "MacTidy", dependencies: ["TidyCore", "TidyArt", .product(name: "Sparkle", package: "Sparkle")]),
        // Renders the whole illustration library to PNG for review; not part of the app bundle.
        .executableTarget(name: "ArtSheet", dependencies: ["TidyArt"]),
        .testTarget(name: "TidyCoreTests", dependencies: ["TidyCore"]),
        .testTarget(name: "TidyArtTests", dependencies: ["TidyArt"]),
    ]
)
