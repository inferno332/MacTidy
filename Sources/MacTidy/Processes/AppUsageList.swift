// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// Apps by how much they use, helpers included.
struct AppUsageList: View {
    enum Order { case memory, cpu }
    let model: ProcessesModel
    let search: String
    let startup: [StartupItem]
    /// False lists every process on its own row.
    var isGrouped = true
    /// Identifiers, one per line.
    @AppStorage("pinnedApps") private var pinned = ""
    @AppStorage("processSortKey") private var sortKey = ProcessSort.Key.memory
    @AppStorage("processSortAscending") private var sortAscending = false
    /// Group ids, so a group stays open when the list refreshes.
    @State private var expanded: Set<String> = []
    @State private var request: StopRequest?
    /// Read only while the search starts with ":".
    @State private var ports: [Int32: [ProcessDetails.Port]] = [:]

    var body: some View {
        let groups = visible
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                header(String(localized: "Apps and processes (\(groups.count))"), .name, help: String(localized: "Sort by name"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                header(String(localized: "Memory"), .memory).frame(width: AppUsageRow.memoryWidth, alignment: .trailing)
                header("CPU", .cpu, help: String(localized: "Sort by CPU. 100% is one fully busy core."))
                    .frame(width: AppUsageRow.cpuWidth, alignment: .trailing)
                header(String(localized: "Power"), .power, help: String(localized: "Sort by power. macOS gives no number for processes of other users."))
                    .frame(width: AppUsageRow.powerWidth, alignment: .trailing)
                header("PID", .pid).frame(width: AppUsageRow.pidWidth, alignment: .trailing)
                Color.clear.frame(width: AppUsageRow.menuWidth, height: 1)
            }
            .font(.callout.weight(.semibold)).foregroundStyle(.secondary)
            .padding(.horizontal, 14).frame(height: 34)
            Divider()
            if let error = model.error { ErrorBanner(message: error).padding(14) }
            StopResultBanner(model: model, request: $request)
            ScrollView {
                LazyVStack(spacing: 0) {
                    IdleHelpersSection(model: model)
                    ForEach(groups) { group in
                        row(group, isExpanded: isGrouped ? binding(for: group) : nil)
                        if isGrouped, isOpen(group) {
                            ForEach(members(of: group)) { row($0, isMember: true) }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .overlay { if groups.isEmpty, !query.isEmpty { ContentUnavailableView.search(text: search) } }
        }
        .cardBackground()
        .stopConfirmation($request, model: model)
        .task(id: query.isPortSearch) { ports = query.isPortSearch ? await ListeningPorts.read() : [:] }
    }

    private func row(_ group: ProcessGroup, isExpanded: Binding<Bool>? = nil, isMember: Bool = false) -> some View {
        AppUsageRow(group: group, startup: startup, isExpanded: isExpanded, isMember: isMember,
                    pin: isGrouped && !isMember ? .init(isPinned: pins.contains(group.id)) { togglePin(group.id) } : nil) {
            request = .init(name: group.name, process: group.main, force: $0)
        }
    }

    private func isOpen(_ group: ProcessGroup) -> Bool { expanded.contains(group.id) || query.opens(group) }

    /// A group opened by the search shows only the helpers that were found.
    private func members(of group: ProcessGroup) -> [ProcessGroup] {
        query.opens(group) ? group.memberRows.filter { query.matches($0.main) } : group.memberRows
    }

    private func binding(for group: ProcessGroup) -> Binding<Bool> {
        Binding { isOpen(group) } set: { if $0 { expanded.insert(group.id) } else { expanded.remove(group.id) } }
    }

    private func header(_ title: String, _ key: ProcessSort.Key, help: String? = nil) -> some View {
        Button {
            var next = sort
            next.select(key)
            (sortKey, sortAscending) = (next.key, next.ascending)
        } label: {
            HStack(spacing: 3) {
                Text(title)
                if sortKey == key { Image(systemName: sortAscending ? "chevron.up" : "chevron.down").font(.caption2) }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(sortKey == key ? .primary : .secondary)
        .help(help ?? String(localized: "Sort by \(title)"))
        .accessibilityAddTraits(sortKey == key ? .isSelected : [])
    }

    private var sort: ProcessSort { .init(key: sortKey, ascending: sortAscending) }

    private var visible: [ProcessGroup] {
        let pins = pins
        let found = (isGrouped ? model.groups : model.groups.flatMap(\.memberRows)).filter(query.matches)
        return found.sorted { first, second in
            let isFirstPinned = pins.contains(first.id)
            if isFirstPinned != pins.contains(second.id) { return isFirstPinned }
            return sort.areInOrder(first, second)
        }
    }

    private var query: ProcessSearch { .init(search, ports: ports) }
    private var pins: Set<String> { Set(pinned.split(separator: "\n").map(String.init)) }
    private func togglePin(_ id: String) { pinned = pins.symmetricDifference([id]).sorted().joined(separator: "\n") }
}
