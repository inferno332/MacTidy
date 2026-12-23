// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import RolyCore

/// Old files and idle disk images that the user can pick from. Nothing starts ticked.
struct MaintenanceFindsSection: View {
    @Bindable var model: MaintenanceFindsModel
    @State private var isEjecting = false
    @State private var showSavedStates = true
    @State private var showPreferences = true
    @State private var showImages = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        VStack(alignment: .leading, spacing: 0) {
            LedgerSectionHeader(title: String(localized: "Leftovers"), horizontalPadding: 24)
                .padding(.top, 8)

            HStack(spacing: 12) {
                RowSymbol(name: "doc.text.magnifyingglass", color: .softTeal)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Find old leftovers")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(ink)
                    Text("Window states not used for 30 days, damaged preference files and disk images that are still mounted.")
                        .font(.system(size: 12))
                        .foregroundStyle(muted)
                }
                Spacer(minLength: 12)
                if model.isScanning { ProgressView().controlSize(.small) }
                Button("Look") { Task { await model.scan() } }
                    .ledgerButton()
                    .disabled(model.isScanning || model.isWorking)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }

            if model.foundNothing {
                Text("Nothing found")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(muted)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
            }

            files(model.savedStates, title: String(localized: "Saved window states"), isExpanded: $showSavedStates)
            files(model.preferences, title: String(localized: "Damaged preference files"), isExpanded: $showPreferences)
            images
            ForEach(model.imageErrors, id: \.self) {
                ErrorBanner(message: $0)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 8)
            }

            Text("Files go to the Trash and can be restored in History. Apple's own preference files are never listed.")
                .font(.system(size: 11.5))
                .foregroundStyle(muted)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
        }
    }

    @ViewBuilder private func files(_ finds: [MaintenanceFind]?, title: String, isExpanded: Binding<Bool>) -> some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        if let finds, !finds.isEmpty {
            Button { withMotion(Motion.settle) { isExpanded.wrappedValue.toggle() } } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(muted)
                        .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0))
                    Text("\(title) (\(finds.count))")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(ink)
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }

            if isExpanded.wrappedValue {
                ForEach(finds) { find in
                    HStack(spacing: 12) {
                        LedgerCheckbox(isChecked: $model.chosenFiles[contains: find.id], label: find.name)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(find.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(ink)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text("Last used \(find.modified.formatted(date: .abbreviated, time: .omitted))")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(muted)
                        }
                        Spacer(minLength: 10)
                        Text(bytes(find.size))
                            .font(.system(size: 11.5, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(muted)
                    }
                    .padding(.leading, 44)
                    .padding(.trailing, 24)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if model.chosenFiles.contains(find.id) { model.chosenFiles.remove(find.id) }
                        else { model.chosenFiles.insert(find.id) }
                    }
                    .help(find.path)
                    .contextMenu { showInFinder(find.path) }
                    .transition(.unfold)
                }
            }
        }
    }

    private func showInFinder(_ path: String) -> some View {
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)]) }
    }

    @ViewBuilder private var images: some View {
        let ink = Surface.ink(scheme)
        let muted = Surface.muted(scheme)

        if let images = model.images, !images.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Button { withMotion(Motion.settle) { showImages.toggle() } } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(muted)
                                .rotationEffect(.degrees(showImages ? 90 : 0))
                            Text("Disk images nobody is using (\(images.count))")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(ink)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button("Eject Selected…", systemImage: "eject") { isEjecting = true }
                        .ledgerButton()
                        .disabled(model.chosenImages.isEmpty || model.isWorking)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }

                if showImages {
                    ForEach(images) { image in
                        HStack(spacing: 12) {
                            LedgerCheckbox(isChecked: $model.chosenImages[contains: image.id], label: image.name)
                            Text(image.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(ink)
                            Spacer()
                        }
                        .padding(.leading, 44)
                        .padding(.trailing, 24)
                        .padding(.vertical, 8)
                        .overlay(alignment: .bottom) { Rectangle().fill(Surface.hairline(scheme)).frame(height: 1).padding(.horizontal, 24) }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if model.chosenImages.contains(image.id) { model.chosenImages.remove(image.id) }
                            else { model.chosenImages.insert(image.id) }
                        }
                        .help(image.imagePath)
                        .contextMenu { showInFinder(image.imagePath) }
                        .transition(.unfold)
                    }
                }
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
