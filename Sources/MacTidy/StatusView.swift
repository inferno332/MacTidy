// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import TidyCore

struct StatusView: View {
    @State private var status: SystemStatus?
    @State private var error: String?
    @State private var live: LiveMetrics?
    @State private var isLoading = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let error { ErrorBanner(message: error) }
                if let live { meters(live) }
                if let status {
                    content(status)
                } else if isLoading {
                    ProgressView("Đang đọc tình trạng máy…").frame(maxWidth: .infinity, minHeight: 200)
                }
            }
            .padding(24)
        }
        .navigationTitle("Tình trạng máy")
        .toolbar {
            ToolbarItem {
                Button("Làm mới", systemImage: "arrow.clockwise") { Task { await refresh() } }
                    .disabled(isLoading)
            }
        }
        .task { await refresh() }
        .task {
            var sampler = LiveSampler()
            while !Task.isCancelled {
                live = sampler.sample()
                // A short first gap makes the CPU meter appear quickly.
                try? await Task.sleep(for: live?.cpuPercent == nil ? .milliseconds(500) : .seconds(2))
            }
        }
    }

    private func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            status = try await MoleCLI.locate().status()
            error = nil
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private func meters(_ m: LiveMetrics) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14)], spacing: 14) {
            if let cpu = m.cpuPercent {
                Meter(title: "CPU", percent: cpu, detail: "\(ProcessInfo.processInfo.processorCount) nhân")
            }
            if let memory = m.memory { Meter(title: "Bộ nhớ", usage: memory) }
            if let disk = m.disk { Meter(title: "Ổ đĩa", usage: disk) }
        }
    }

    @ViewBuilder
    private func content(_ s: SystemStatus) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if let score = s.healthScore {
                Text("\(score)").font(.system(size: 52, weight: .semibold, design: .rounded)).monospacedDigit()
                Text("/ 100 điểm sức khỏe").foregroundStyle(.secondary)
            }
            Spacer()
            if let uptime = s.uptime { Text("Đã chạy \(uptime)").foregroundStyle(.secondary) }
        }
        if let message = s.healthScoreMsg, !message.isEmpty { Text(message) }

        if let processes = s.topProcesses, !processes.isEmpty {
            Text("Tiến trình dùng nhiều CPU").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 8) {
                ForEach(processes) { process in
                    GridRow {
                        Text(process.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        Text(String(format: "%.1f%%", process.cpu)).gridColumnAlignment(.trailing)
                        Text(process.memoryBytes.map(bytes) ?? "–")
                            .foregroundStyle(.secondary).gridColumnAlignment(.trailing)
                    }
                    .monospacedDigit()
                }
            }
        }
    }
}

private struct Meter: View {
    let title: String
    let percent: Double
    let detail: String

    init(title: String, percent: Double, detail: String) {
        self.title = title
        self.percent = percent
        self.detail = detail
    }

    init(title: String, usage: LiveMetrics.Usage) {
        self.init(title: title, percent: usage.percent,
                  detail: "\(bytes(usage.used)) / \(bytes(usage.total))")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.headline).lineLimit(1)
                Spacer()
                Text(String(format: "%.0f%%", percent)).monospacedDigit()
            }
            ProgressView(value: min(max(percent, 0), 100), total: 100)
                .tint(percent >= 90 ? .red : percent >= 75 ? .orange : .accentColor)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}
