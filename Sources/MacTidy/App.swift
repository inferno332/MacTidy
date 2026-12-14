// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

@main
struct MacTidyApp: App {
    var body: some Scene {
        WindowGroup {
            RootView().frame(minWidth: 780, minHeight: 520)
        }
        .defaultSize(width: 940, height: 640)
    }
}

struct RootView: View {
    enum Page: Hashable { case status, disk }
    @State private var page: Page? = .status
    @State private var disk = DiskModel()

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                Label("Tình trạng máy", systemImage: "gauge.with.dots.needle.50percent").tag(Page.status)
                Label("Dung lượng ổ đĩa", systemImage: "internaldrive").tag(Page.disk)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
            .safeAreaInset(edge: .bottom) {
                Text("Dùng Mole CLI của tw93 (GPL-3.0). Không liên kết với dự án Mole.")
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding()
            }
        } detail: {
            switch page ?? .status {
            case .status: StatusView()
            case .disk: DiskView(model: disk)
            }
        }
    }
}

func bytes(_ value: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
}

struct ErrorBanner: View {
    let message: String
    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange).textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
