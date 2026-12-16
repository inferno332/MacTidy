// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Data of a tool that keeps its own records. Moving parts of it away breaks the tool,
/// so the tool itself should clean it up.
public struct ToolData: Equatable, Sendable {
    public let tool: String
    /// Frees space with the tool's own command. MacTidy only offers to copy it.
    public let command: String

    private static let docker = "docker system prune"
    private static let known: [(folder: String, data: ToolData)] = [
        ("Library/Containers/com.docker.docker", .init(tool: "Docker", command: docker)),
        (".docker", .init(tool: "Docker", command: docker)),
        ("Library/Group Containers/HUAQ24HBR6.dev.orbstack", .init(tool: "OrbStack", command: docker)),
        (".orbstack", .init(tool: "OrbStack", command: docker)),
        (".ollama", .init(tool: "Ollama", command: "ollama rm <model>")),
        ("Library/Developer/CoreSimulator", .init(tool: "Simulator", command: "xcrun simctl delete unavailable")),
    ]

    /// The tool that owns the item, or a folder around it.
    public static func at(_ path: String, home: String = URL.homeDirectory.path) -> ToolData? {
        let path = path.lowercased()
        return known.first { entry in
            let folder = "\(home)/\(entry.folder)".lowercased()
            return path == folder || path.hasPrefix(folder + "/")
        }?.data
    }
}
