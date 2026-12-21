// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import RolyCore

/// What maintenance can find that the user may remove. Nothing starts selected.
@MainActor @Observable
final class MaintenanceFindsModel {
    private(set) var savedStates: [MaintenanceFind]?
    private(set) var preferences: [MaintenanceFind]?
    private(set) var images: [MountedImage]?
    private(set) var isScanning = false
    private(set) var isWorking = false
    private(set) var result: RemovalResult?
    private(set) var imageErrors: [String] = []
    var chosenFiles: Set<MaintenanceFind.ID> = []
    var chosenImages: Set<MountedImage.ID> = []

    var chosen: [MaintenanceFind] { ((savedStates ?? []) + (preferences ?? [])).filter { chosenFiles.contains($0.id) } }
    /// The search ran and every group came back empty.
    var foundNothing: Bool {
        !isScanning && imageErrors.isEmpty && savedStates?.isEmpty == true && preferences?.isEmpty == true && images?.isEmpty == true
    }
    var chosenSize: Int64 { chosen.reduce(0) { $0 + $1.size } }

    func scan() async {
        guard !isScanning else { return }
        isScanning = true
        defer { isScanning = false }
        let found = await Task.detached { (MaintenanceFinds.staleSavedStates(), MaintenanceFinds.brokenPreferences()) }.value
        (savedStates, preferences) = found
        chosenFiles = []
        imageErrors = []
        await scanImages()
    }

    func trash(using history: HistoryStore) async {
        let moving = chosen
        guard !moving.isEmpty else { return }
        isWorking = true
        defer { isWorking = false }
        let title = String(localized: "\(moving.count) items from Maintenance")
        let outcome = await OperationGate.shared.run(title) {
            await history.remove(moving.map(\.request), title: title) {
                // An app may have opened after the files were chosen.
                OpenApps.running().owner(of: $0)?.name
            }
        }
        guard let outcome else { return }
        result = outcome
        let gone = Set(outcome.moved.map(\.original.path))
        savedStates?.removeAll { gone.contains($0.path) }
        preferences?.removeAll { gone.contains($0.path) }
        chosenFiles.subtract(gone)
    }

    func eject() async {
        isWorking = true
        defer { isWorking = false }
        imageErrors = []
        for image in images ?? [] where chosenImages.contains(image.id) {
            do { try await DiskImages.eject(image) } catch { imageErrors.append("\(image.name): \(error.localizedDescription)") }
        }
        chosenImages = []
        await scanImages()
    }

    func dismissResult() { result = nil }

    private func scanImages() async {
        do {
            images = try await DiskImages.idle()
        } catch {
            images = []
            imageErrors.append(error.localizedDescription)
        }
    }
}
