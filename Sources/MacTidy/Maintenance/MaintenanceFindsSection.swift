// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

/// Old files and idle disk images that the user can pick from. Nothing starts ticked.
struct MaintenanceFindsSection: View {
    @Bindable var model: MaintenanceFindsModel
    @State private var isEjecting = false

    var body: some View {
        Section {
            HStack(spacing: 12) {
                IconTile(symbol: "sparkle.magnifyingglass", color: .pink, size: 36)
                VStack(alignment: .leading) {
                    Text("Find old leftovers").font(.headline)
                    Text("Window states not used for 30 days, damaged preference files and disk images that are still mounted.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if model.isScanning { ProgressView().controlSize(.small) }
                Button("Look") { Task { await model.scan() } }.disabled(model.isScanning || model.isWorking)
            }
            .padding(.vertical, 8)
            files(model.savedStates, title: String(localized: "Saved window states"),
                  empty: String(localized: "No window states older than 30 days."))
            files(model.preferences, title: String(localized: "Damaged preference files"),
                  empty: String(localized: "No damaged preference files."))
            images
        } footer: {
            Text("Files go to the Trash and can be restored in History. Apple's own preference files are never listed.")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func files(_ finds: [MaintenanceFind]?, title: String, empty: String) -> some View {
        if let finds {
            DisclosureGroup("\(title) (\(finds.count))") {
                if finds.isEmpty { Text(empty).foregroundStyle(.secondary) }
                ForEach(finds) { find in
                    Toggle(isOn: $model.chosenFiles[contains: find.id]) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(find.name).lineLimit(1).truncationMode(.middle)
                                Text("Last used \(find.modified.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(bytes(find.size)).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    .help(find.path)
                }
            }
        }
    }

    @ViewBuilder private var images: some View {
        if let images = model.images {
            DisclosureGroup("Disk images nobody is using (\(images.count))") {
                if images.isEmpty { Text("No mounted disk images are idle.").foregroundStyle(.secondary) }
                ForEach(images) { image in
                    Toggle(image.name, isOn: $model.chosenImages[contains: image.id])
                        .help(image.imagePath)
                }
                if !images.isEmpty {
                    Button("Eject Selected…", systemImage: "eject") { isEjecting = true }
                        .disabled(model.chosenImages.isEmpty || model.isWorking)
                }
                ForEach(model.imageErrors, id: \.self) { ErrorBanner(message: $0) }
            }
            .confirmationDialog("Eject \(model.chosenImages.count) disk images?", isPresented: $isEjecting) {
                Button("Eject") { Task { await model.eject() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Only images that no app has open are listed. An image that became busy stays mounted.")
            }
        }
    }
}
