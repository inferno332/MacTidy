// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Roly",
    platforms: [.macOS(.v14)],
    products: [.library(name: "RolyCore", targets: ["RolyCore"])],
    // Sparkle updates Roly itself from the appcast on GitHub.
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0")],
    targets: [
        .target(name: "RolyCore"),
        // The illustration library: Roly and the module objects. No app logic.
        .target(name: "RolyArt", resources: [.copy("Pixel"), .copy("Cotton")]),
        .executableTarget(name: "Roly", dependencies: ["RolyCore", "RolyArt", .product(name: "Sparkle", package: "Sparkle")]),
        // Renders the whole illustration library to PNG for review; not part of the app bundle.
        .executableTarget(name: "ArtSheet", dependencies: ["RolyArt"]),
        .testTarget(name: "RolyCoreTests", dependencies: ["RolyCore"]),
        .testTarget(name: "RolyArtTests", dependencies: ["RolyArt"]),
    ]
)
