// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A mounted installer or disk image.
public struct MountedImage: Equatable, Sendable, Identifiable {
    public let imagePath: String
    /// The whole disk, for example `/dev/disk4`. Ejecting it unmounts every volume of the image.
    public let device: String
    public let mountPoints: [String]
    public var id: String { device }
    public var name: String { URL(filePath: imagePath).lastPathComponent }
}

public enum DiskImages {
    public typealias Runner = @Sendable (URL, [String]) async throws -> Data

    static let hdiutil = URL(filePath: "/usr/bin/hdiutil")
    static let lsof = URL(filePath: "/usr/sbin/lsof")
    public static let listArguments = ["info", "-plist"]

    /// Never forced: an image that something still uses stays mounted.
    public static func ejectArguments(_ image: MountedImage) -> [String] { ["detach", image.device] }

    /// Images from a `.dmg` or `.iso` file that are mounted under `/Volumes`.
    public static func parse(_ data: Data) -> [MountedImage] {
        guard let root = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let images = root["images"] as? [[String: Any]] else { return [] }
        return images.compactMap { image in
            guard let path = image["image-path"] as? String,
                  ["dmg", "iso"].contains(URL(filePath: path).pathExtension.lowercased()),
                  let entities = image["system-entities"] as? [[String: Any]] else { return nil }
            let mounts = entities.compactMap { $0["mount-point"] as? String }.filter { $0.hasPrefix("/Volumes/") }
            let device = entities.compactMap { $0["dev-entry"] as? String }.min { $0.count < $1.count }
            guard let device, !mounts.isEmpty else { return nil }
            return MountedImage(imagePath: path, device: device, mountPoints: mounts)
        }
    }

    /// Mounted images that no process has a file open on.
    public static func idle(using runner: Runner = { try await CommandRunner.run($0, $1) }) async throws -> [MountedImage] {
        var idle: [MountedImage] = []
        for image in parse(try await runner(hdiutil, listArguments)) {
            if await !usesFiles(image, using: runner) { idle.append(image) }
        }
        return idle
    }

    public static func eject(_ image: MountedImage, using runner: Runner = { try await CommandRunner.run($0, $1) }) async throws {
        _ = try await runner(hdiutil, ejectArguments(image))
    }

    /// `lsof` exits with 1 when nothing is open. Any other failure counts as in use, because it cannot be known.
    static func usesFiles(_ image: MountedImage, using runner: Runner) async -> Bool {
        for mount in image.mountPoints {
            do {
                if !(try await runner(lsof, ["-t", mount])).isEmpty { return true }
            } catch CommandError.failed(_, 1, _) {
                continue
            } catch {
                return true
            }
        }
        return false
    }
}
