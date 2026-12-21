// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum CommandError: LocalizedError {
    case failed(command: String, code: Int32, message: String)

    public var errorDescription: String? {
        switch self {
        case let .failed(command, code, message):
            return String(localized: "\(command) failed (code \(code)). \(message)")
        }
    }
}

/// Runs a program with an argument array, never through a shell.
public enum CommandRunner {
    public static func run(
        _ executable: URL, _ arguments: [String], environment extra: [String: String] = [:],
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> Data {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        // Apps opened from Finder do not inherit the shell PATH.
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        process.environment = environment.merging(extra) { $1 }
        process.standardInput = FileHandle.nullDevice
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err

        // waitUntilExit() can miss the exit on a background thread and wait forever.
        let (exits, exit) = AsyncStream.makeStream(of: Void.self)
        process.terminationHandler = { _ in exit.finish() }

        try Task.checkCancellation()
        try process.run()
        return try await withTaskCancellationHandler {
            // Drain both pipes at once so a full buffer cannot block the child.
            async let output = readAll(out, onLine: onLine)
            async let errors = readAll(err)
            let (data, errorData) = await (output, errors)
            // Finishes at once when the program has already ended. Runs to the
            // end even after a cancel, because the exit code is read below.
            await Task { for await _ in exits {} }.value
            try Task.checkCancellation()
            guard process.terminationStatus == 0 else {
                let text = String(decoding: errorData, as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                throw CommandError.failed(
                    command: executable.lastPathComponent, code: process.terminationStatus,
                    message: String(text.suffix(400)))
            }
            return data
        } onCancel: {
            process.terminate()
        }
    }

    /// Reads the pipe to the end. With `onLine`, each line is passed on as soon as it arrives.
    private static func readAll(_ pipe: Pipe, onLine: (@Sendable (String) -> Void)? = nil) async -> Data {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let handle = pipe.fileHandleForReading
                guard let onLine else { return continuation.resume(returning: handle.readDataToEndOfFile()) }
                var data = Data(), lineStart = 0
                while true {
                    let chunk = handle.availableData
                    if chunk.isEmpty { break }
                    data.append(chunk)
                    while let end = data[lineStart...].firstIndex(of: UInt8(ascii: "\n")) {
                        onLine(String(decoding: data[lineStart..<end], as: UTF8.self))
                        lineStart = end + 1
                    }
                }
                continuation.resume(returning: data)
            }
        }
    }
}
