// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct StartupItem: Identifiable, Equatable, Sendable {
    public enum Scope: String, Sendable { case user, shared, system }
    /// Why an item is shown without a switch.
    public enum Lock: Sendable { case needsAdministrator, security }
    public let label: String
    public let file: URL
    public let program: String
    public let scope: Scope
    public let isEnabled: Bool
    public let isProgramMissing: Bool
    /// The program is on a drive that is not connected, so it is not lost.
    public var isOnDisconnectedDisk = false
    public var behavior = LaunchBehavior()
    public var id: String { file.path }
    /// System daemons need administrator rights, and security software is
    /// left alone, so both are shown only.
    public var lock: Lock? {
        if scope == .system { .needsAdministrator } else if Self.isSecuritySoftware(label) { .security } else { nil }
    }
    public var canToggle: Bool { lock == nil }
    /// The user's own launch file whose program is gone. Never security software.
    public var isRemovable: Bool { isProgramMissing && scope == .user && canToggle }
    /// The outermost app that contains the program.
    public var appURL: URL? {
        program.range(of: ".app/").map { URL(filePath: program[..<$0.lowerBound] + ".app") }
    }
    public var displayName: String { appURL?.deletingPathExtension().lastPathComponent ?? label }

    /// The company in a reverse-DNS label: `com.google.keystone` gives "Google".
    public var vendor: String? {
        let parts = label.split(separator: ".")
        guard parts.count >= 3, parts[0].count <= 3, parts[1].count > 1 else { return nil }
        return parts[1].prefix(1).uppercased() + parts[1].dropFirst()
    }

    /// Items of one app, or of one vendor when there is no app, share a group.
    var groupKey: String {
        if let appURL { return appURL.path }
        let parts = label.split(separator: ".")
        return parts.count >= 3 ? parts.prefix(2).joined(separator: ".") : label
    }

    var groupName: String { appURL?.deletingPathExtension().lastPathComponent ?? vendor ?? label }

    /// Name, label or path contains every word of the query.
    public func matches(_ query: String) -> Bool {
        query.split(separator: " ").allSatisfy { word in
            [displayName, label, program, file.path].contains { $0.localizedCaseInsensitiveContains(word) }
        }
    }

    /// Security and device management software. Turning it off leaves the Mac
    /// unprotected or unmanaged, so the user has to do it on purpose elsewhere.
    private static let securityPrefixes = [
        "com.crowdstrike.", "com.sentinelone.", "com.jamf.", "com.jamfsoftware.", "com.microsoft.wdav", "com.microsoft.intune",
        "com.malwarebytes.", "com.sophos.", "com.eset.", "com.kaspersky.", "com.bitdefender.", "com.avast.",
        "com.symantec.", "com.norton.", "com.mcafee.", "com.paloaltonetworks.", "com.zscaler.", "com.cisco.secureclient",
        "com.vmware.carbonblack.", "com.tanium.", "io.kandji.", "com.kandji.", "com.addigy.", "com.objective-see.",
        "com.googlecode.munki.",
    ]

    static func isSecuritySoftware(_ label: String) -> Bool {
        let label = label.lowercased()
        return securityPrefixes.contains { label.hasPrefix($0) }
    }
}
