// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Who records sound now, and whether a camera is on.
public struct CaptureUse: Equatable, Sendable {
    /// Names of the apps and tools that use the microphone.
    public var microphone: Set<String> = []
    public var isCameraOn = false
    public init(microphone: Set<String> = [], isCameraOn: Bool = false) {
        self.microphone = microphone
        self.isCameraOn = isCameraOn
    }

    /// The name to show for a program that records, or nil for a part of macOS, such as the one that waits for "Siri".
    public static func name(ofProgram path: String) -> String? {
        if path.contains("/WebKit.framework/") { return "Safari" }
        if ["/System/Library/", "/usr/libexec/", "/usr/sbin/"].contains(where: path.hasPrefix) { return nil }
        // The outermost app: a browser records in a helper app inside its own bundle.
        let parts = path.split(separator: "/")
        if let app = parts.first(where: { $0.hasSuffix(".app") }) { return String(app.dropLast(4)) }
        return parts.last.map(String.init)
    }
}

/// Decides which changes are worth a notification.
public struct CaptureAlerts: Sendable {
    public enum Event: Equatable, Sendable { case microphone(app: String), camera }
    /// An app that stops and starts again within this time is not told twice.
    static let quietTime: TimeInterval = 60

    private var last = CaptureUse()
    private var lastSeen: [String: Date] = [:]
    private static let camera = "/camera"

    /// What was already on at the start is not news.
    public init(_ use: CaptureUse = CaptureUse()) { last = use }

    public mutating func update(_ use: CaptureUse, muted: Set<String> = [], now: Date = .now) -> [Event] {
        // While something is on, its quiet time starts over.
        for key in keys(last) { lastSeen[key] = now }
        let started = keys(use).subtracting(keys(last)).filter { key in
            lastSeen[key].map { now.timeIntervalSince($0) > Self.quietTime } ?? true
        }
        last = use
        return started.subtracting(muted).sorted().map { $0 == Self.camera ? .camera : .microphone(app: $0) }
    }

    private func keys(_ use: CaptureUse) -> Set<String> { use.isCameraOn ? use.microphone.union([Self.camera]) : use.microphone }
}
