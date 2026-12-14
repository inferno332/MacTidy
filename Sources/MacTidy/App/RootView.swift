// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

struct RootView: View {
    @SceneStorage("page") private var page = Page.status
    // Models live here so a scan survives switching pages.
    @State private var status = StatusModel()
    @State private var clean = CleanModel()
    @State private var apps = AppsModel()
    @State private var processes = ProcessesModel()
    @State private var startup = StartupModel()
    @State private var updates = UpdatesModel()
    @State private var disk = DiskModel()
    @State private var maintenance = MaintenanceModel()

    var body: some View {
        NavigationSplitView {
            List(selection: Binding($page)) {
                ForEach(Page.groups, id: \.pages) { group in
                    if let title = group.title {
                        Section(title) { rows(group.pages) }
                    } else {
                        rows(group.pages)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 200)
        } detail: {
            Group {
                switch page {
                case .status: StatusView(model: status, startup: startup, processes: processes) { page = $0 }
                case .clean: CleanView(model: clean)
                case .apps: AppsView(model: apps)
                case .disk: DiskView(model: disk)
                case .history: HistoryView()
                case .processes: ProcessesView(model: processes)
                case .startup: StartupView(model: startup)
                case .updates: UpdatesView(model: updates)
                case .maintenance: MaintenanceView(model: maintenance)
                case .tools: ToolsView()
                }
            }
            .navigationTitle(page.title)
            .scrollContentBackground(.hidden)
            .background(PageBackground(color: page.color))
        }
        .focusedSceneValue(\.page, $page)
    }

    private func rows(_ pages: [Page]) -> some View {
        ForEach(pages) { page in
            Label {
                Text(page.title)
            } icon: {
                IconTile(symbol: page.symbol, color: page.color, size: 22)
            }
            .padding(.vertical, 2)
        }
    }
}
