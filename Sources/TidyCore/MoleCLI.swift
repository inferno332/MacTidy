// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum MoleError: LocalizedError {
    case notInstalled
    case failed(code: Int32, message: String)

    public var errorDescription: String? {
        switch self {
        case .notInstalled:
            return "Không tìm thấy Mole CLI. Cài bằng: brew install mole"
        case let .failed(code, message):
            return "Mole CLI báo lỗi (mã \(code)). \(message)"
        }
    }
}

/// Runs read-only Mole commands. Arguments are passed directly, never through a
/// shell, and only `status` and `analyze` are exposed, so nothing can be deleted.
public struct MoleCLI: Sendable {
    public let executable: URL

    public init(executable: URL) { self.executable = executable }

    /// Apps opened from Finder do not inherit the shell PATH.
    public static func locate() throws -> MoleCLI {
        for path in ["/opt/homebrew/bin/mo", "/usr/local/bin/mo"]
        where FileManager.default.isExecutableFile(atPath: path) {
            return MoleCLI(executable: URL(fileURLWithPath: path))
        }
        throw MoleError.notInstalled
    }

    public func status() async throws -> SystemStatus {
        try MoleJSON.decode(SystemStatus.self, from: await run(["status", "--json"]))
    }

    public func analyze(_ folder: URL) async throws -> DiskReport {
        try MoleJSON.decode(DiskReport.self, from: await run(["analyze", "--json", folder.path]))
    }

    func run(_ arguments: [String]) async throws -> Data {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err

        try Task.checkCancellation()
        try process.run()
        return try await withTaskCancellationHandler {
            // Drain both pipes at once so a full buffer cannot block the child.
            async let output = Self.readAll(out)
            async let errors = Self.readAll(err)
            let (data, errorData) = await (output, errors)
            process.waitUntilExit()
            try Task.checkCancellation()
            guard process.terminationStatus == 0 else {
                let text = String(decoding: errorData, as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                throw MoleError.failed(code: process.terminationStatus, message: text)
            }
            return data
        } onCancel: {
            process.terminate()
        }
    }

    private static func readAll(_ pipe: Pipe) async -> Data {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: pipe.fileHandleForReading.readDataToEndOfFile())
            }
        }
    }
}
