// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import TidyCore

/// The charge of connected accessories, read when the page opens and on request.
/// It never starts `mo status`.
@MainActor @Observable
final class AccessoriesModel {
    private(set) var registry: [Accessory] = []
    private(set) var checked: Date?
    private(set) var isReading = false

    func refresh() async {
        guard !isReading else { return }
        isReading = true
        defer { isReading = false }
        registry = await Task.detached { Accessories.read() }.value
        checked = .now
    }
}
