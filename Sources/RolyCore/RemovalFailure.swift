// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct RemovalFailure: Equatable, Sendable, Identifiable {
    /// What to do about it, in the order shown.
    public enum Kind: CaseIterable, Sendable { case permission, inUse, changed, protected, missing, other }

    public let path: String
    public let reason: String
    public let kind: Kind
    public var id: String { path }

    init(path: String, error: any Error) {
        self.path = path
        reason = error.localizedDescription
        kind = Self.kind(of: error)
    }

    private static func kind(of error: any Error) -> Kind {
        if let rejection = error as? PathRejection {
            return switch rejection {
            case .missing: .missing
            case .changed, .keptCopyChanged: .changed
            case .inUse: .inUse
            case .ownedByTool, .insidePackage, .invalid, .outsideAllowedArea, .protected, .excluded: .protected
            }
        }
        return switch (error as? CocoaError)?.code {
        case .fileReadNoPermission, .fileWriteNoPermission: .permission
        case .fileNoSuchFile, .fileReadNoSuchFile: .missing
        default: .other
        }
    }
}
