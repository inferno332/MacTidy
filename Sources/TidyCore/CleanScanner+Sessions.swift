// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

extension CleanScanner {
    /// Conversation files from AI coding tools that were not touched recently,
    /// one row per project. Only session files match, so settings and memory are left alone.
    public func aiSessions(olderThan days: Int = 60, now: Date = .now) async -> [CleanItem] {
        let limit = now.addingTimeInterval(-Double(days) * 86_400)
        func oldSessions(_ folder: String) -> [URL] {
            files(in: URL(filePath: home).appending(path: folder), depth: 8) { file in
                guard file.lastPathComponent.hasSuffix(".jsonl") || file.lastPathComponent.hasSuffix(".jsonl.zst"),
                      let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                else { return false }
                return date < limit
            }
        }
        return projectRows(oldSessions(".claude/projects"), title: "Claude Code", root: "/.claude/projects/")
            // Cursor keeps other data of the project beside its transcripts.
            + projectRows(oldSessions(".cursor/projects").filter { $0.path.contains("/agent-transcripts/") }, title: "Cursor", root: "/.cursor/projects/")
            + codexRows(oldSessions(".codex/sessions"), tool: "Codex", folder: ".codex/sessions")
            + codexRows(oldSessions(".codex/archived_sessions"), tool: String(localized: "Codex (archived)"), folder: ".codex/archived_sessions")
    }

    /// Claude Code and Cursor keep one folder for each project.
    private func projectRows(_ files: [URL], title: String, root: String) -> [CleanItem] {
        func projectFolder(_ file: URL) -> String {
            guard let end = file.path.range(of: root)?.upperBound else { return file.path }
            return String(file.path[..<end] + file.path[end...].prefix { $0 != "/" })
        }
        return Dictionary(grouping: files, by: projectFolder).map { folder, files in
            let project = files.lazy.compactMap(Self.workingFolder).first.map(Self.short)
            return sessions(files, title: title, project: project ?? (folder as NSString).lastPathComponent, location: folder)
        }
    }

    /// Codex sorts by date, so the project comes from the files themselves.
    private func codexRows(_ files: [URL], tool: String, folder: String) -> [CleanItem] {
        Dictionary(grouping: files, by: Self.workingFolder).map { project, files in
            let files = files.sorted { $0.path < $1.path }
            // The folder is shared, so a row with a known project is placed at its first file.
            return sessions(files, title: tool, project: project.map(Self.short) ?? String(localized: "unknown project"),
                            location: project == nil ? home + "/" + folder : files[0].path)
        }
    }

    private func sessions(_ files: [URL], title: String, project: String, location: String) -> CleanItem {
        CleanItem(category: .aiSession, title: "\(title): \(project)", location: location, requests: files.map {
            .init(path: $0.path, size: FileSize.allocated(at: $0), purpose: .userFile)
        })
    }

    private static func short(_ path: String) -> String { (path as NSString).abbreviatingWithTildeInPath }

    /// The folder a session was started in, which both tools write near the
    /// start of the file. Nil for compressed files.
    static func workingFolder(of session: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: session) else { return nil }
        defer { try? handle.close() }
        guard let start = try? handle.read(upToCount: 65_536),
              let match = String(decoding: start, as: UTF8.self).firstMatch(of: /"cwd":\s*("(?:[^"\\]|\\.)+")/) else { return nil }
        return try? JSONDecoder().decode(String.self, from: Data(match.1.utf8))
    }
}
