// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

@MainActor @Observable
final class DiskModel {
    private(set) var trail: [URL] = []
    private(set) var report: DiskReport?
    private(set) var error: String?
    private(set) var isScanning = false
    private var task: Task<Void, Never>?

    func start(at folder: URL) { trail = [folder]; scan() }
    func open(_ entry: DiskReport.Entry) { trail.append(URL(fileURLWithPath: entry.path)); scan() }
    func back() { if trail.count > 1 { trail.removeLast(); scan() } }

    func cancel() {
        task?.cancel()
        isScanning = false
    }

    func scan() {
        guard let folder = trail.last else { return }
        task?.cancel()
        report = nil
        error = nil
        isScanning = true
        task = Task {
            do {
                let result = try await MoleCLI.locate().analyze(folder)
                // A newer scan may have replaced this one while it ran.
                guard !Task.isCancelled else { return }
                report = result
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
            isScanning = false
        }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Quét"
        if panel.runModal() == .OK, let url = panel.url { start(at: url) }
    }
}

struct DiskView: View {
    let model: DiskModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let error = model.error { ErrorBanner(message: error).padding([.horizontal, .top]) }
            if model.isScanning {
                VStack(spacing: 12) {
                    ProgressView("Đang quét…")
                    Button("Dừng") { model.cancel() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let report = model.report {
                results(report)
            } else {
                ContentUnavailableView {
                    Label("Chọn thư mục để quét", systemImage: "folder.badge.questionmark")
                } description: {
                    Text("App chỉ đo dung lượng, không xóa gì.")
                } actions: {
                    Button("Chọn thư mục…") { model.chooseFolder() }.buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle("Dung lượng ổ đĩa")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button("Quay lại", systemImage: "chevron.left") { model.back() }
                    .disabled(model.trail.count < 2)
            }
            ToolbarItem { Button("Quét lại", systemImage: "arrow.clockwise") { model.scan() }.disabled(model.trail.isEmpty) }
            ToolbarItem { Button("Chọn thư mục…", systemImage: "folder") { model.chooseFolder() } }
        }
    }

    @ViewBuilder
    private func results(_ report: DiskReport) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(bytes(report.totalSize)).font(.largeTitle.weight(.semibold)).monospacedDigit()
            Text(report.path).font(.callout).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
            if let status = report.scanStatus, status != .complete {
                ErrorBanner(message: "Có mục không đọc được, nên tổng này có thể thấp hơn thực tế.")
            }
        }
        .padding([.horizontal, .top], 20)

        List(report.entriesBySize) { entry in
            EntryRow(entry: entry, total: report.totalSize) { model.open(entry) }
        }
    }
}

private struct EntryRow: View {
    let entry: DiskReport.Entry
    let total: Int64
    let open: () -> Void

    private var sizeText: String {
        switch entry.scanStatus {
        case .unavailable: "Không rõ"
        case .partial: "≥ \(bytes(entry.size))"
        default: bytes(entry.size)
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.isDir ? "folder.fill" : "doc")
                .foregroundStyle(entry.isDir ? Color.accentColor : .secondary).frame(width: 20)
            Text(entry.name).lineLimit(1).truncationMode(.middle)
            Spacer()
            ProgressView(value: total > 0 ? min(Double(entry.size) / Double(total), 1) : 0).frame(width: 140)
            Text(sizeText).monospacedDigit().frame(width: 100, alignment: .trailing)
            Button("Mở", systemImage: "chevron.right", action: open)
                .labelStyle(.iconOnly).buttonStyle(.borderless)
                .opacity(entry.isDir ? 1 : 0).disabled(!entry.isDir)
        }
        .padding(.vertical, 3)
        .contextMenu {
            Button("Hiện trong Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: entry.path)])
            }
        }
    }
}
