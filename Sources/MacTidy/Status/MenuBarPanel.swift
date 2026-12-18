// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// The panel under the menu bar item. It takes key presses without making
/// MacTidy the active app. Its content exists only while it is open, so
/// nothing keeps running behind a closed panel.
@MainActor
final class MenuBarPanel: NSObject, NSWindowDelegate {
    private final class Panel: NSPanel {
        var onEscape: () -> Void = {}
        override var canBecomeKey: Bool { true }
        override func cancelOperation(_: Any?) { onEscape() }
    }

    private let live: LiveModel, tools: ToolsModel, history: HistoryStore, capture: CaptureModel
    private weak var button: NSStatusBarButton?
    private var panel: Panel?
    private var monitors: [Any] = []

    init(live: LiveModel, tools: ToolsModel, history: HistoryStore, capture: CaptureModel) {
        (self.live, self.tools, self.history, self.capture) = (live, tools, history, capture)
    }

    func toggle(below button: NSStatusBarButton) {
        if panel == nil { open(below: button) } else { close() }
    }

    func close() {
        guard let panel else { return }
        self.panel = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        panel.delegate = nil
        panel.orderOut(nil)
        // Ends the tasks of the views.
        panel.contentView = nil
        live.isPanelOpen = false
        button?.highlight(false)
    }

    private func open(below button: NSStatusBarButton) {
        self.button = button
        live.isPanelOpen = true
        let panel = makePanel()
        self.panel = panel
        place()
        panel.orderFrontRegardless()
        panel.makeKey()
        watchForClicksOutside()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(spaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        // The button drops its highlight when the click that opened the panel ends.
        Task { if self.panel === panel { button.highlight(true) } }
    }

    private func makePanel() -> Panel {
        let view = MenuBarView { [weak self] in self?.close() }
            .environment(live).environment(tools).environment(history).environment(capture)
            .tint(.brand)
        let host = NSHostingView(rootView: view)
        host.safeAreaRegions = []
        host.translatesAutoresizingMaskIntoConstraints = false
        // The translucent background of system menus.
        let material = NSVisualEffectView()
        material.material = .menu
        material.state = .active
        material.addSubview(host)
        // The content alone sets the size. As the panel's own content it would get the height of the hidden title bar on top.
        NSLayoutConstraint.activate([
            host.topAnchor.constraint(equalTo: material.topAnchor), host.bottomAnchor.constraint(equalTo: material.bottomAnchor),
            host.leadingAnchor.constraint(equalTo: material.leadingAnchor), host.trailingAnchor.constraint(equalTo: material.trailingAnchor),
        ])
        // A hidden title bar gives the panel the system's corners and shadow.
        let panel = Panel(contentRect: .zero, styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.title = "MacTidy"
        panel.contentView = material
        panel.setContentSize(host.fittingSize)
        panel.onEscape = { [weak self] in self?.close() }
        panel.delegate = self
        return panel
    }

    /// The content grows when the process list arrives.
    func windowDidResize(_: Notification) { place() }

    private func place() {
        guard let panel, let anchor = buttonFrame, let screen = button?.window?.screen ?? .main else { return }
        panel.setFrameOrigin(PanelPlacement.origin(of: panel.frame.size, below: anchor, on: screen.visibleFrame))
    }

    private var buttonFrame: CGRect? {
        guard let button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    /// A click on the item itself is left to its button, which would reopen the panel otherwise.
    private func watchForClicksOutside() {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let elsewhere = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            MainActor.assumeIsolated { self?.closeUnlessOnButton() }
        }
        let inApp = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            let number = event.windowNumber
            MainActor.assumeIsolated { self?.clicked(inWindow: number) }
            return event
        }
        monitors = [elsewhere, inApp].compactMap(\.self)
    }

    private func closeUnlessOnButton() {
        if buttonFrame?.contains(NSEvent.mouseLocation) != true { close() }
    }

    /// Popovers and questions belong to the panel.
    private func clicked(inWindow number: Int) {
        let family = sequence(first: NSApp.window(withWindowNumber: number)) { $0?.parent ?? $0?.sheetParent }.prefix { $0 != nil }
        if !family.contains(where: { $0 === panel }) { closeUnlessOnButton() }
    }

    @objc private func spaceChanged() { close() }
}
