// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import TidyCore

/// Owns the menu bar item: the live label, the panel on a left click and the
/// menu on a right click.
@MainActor
final class MenuBarItem: NSObject {
    static let shownKey = "showMenuBar"
    static var isShown: Bool { UserDefaults.standard.object(forKey: shownKey) as? Bool ?? true }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let live: LiveModel, tools: ToolsModel
    private let panel: MenuBarPanel
    private var visibility: NSKeyValueObservation?

    init(live: LiveModel, tools: ToolsModel, history: HistoryStore, capture: CaptureModel) {
        (self.live, self.tools) = (live, tools)
        panel = MenuBarPanel(live: live, tools: tools, history: history, capture: capture)
        super.init()
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
        item.button?.setAccessibilityLabel("MacTidy")
        item.behavior = .removalAllowed
        item.isVisible = Self.isShown
        // Command-dragging the item off the menu bar turns the setting off.
        visibility = item.observe(\.isVisible) { [weak self] _, _ in
            Task { @MainActor in self?.saveVisibility() }
        }
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.settingsChanged() }
        }
        followLabel()
    }

    private func saveVisibility() {
        if item.isVisible != Self.isShown { UserDefaults.standard.set(item.isVisible, forKey: Self.shownKey) }
    }

    private func settingsChanged() {
        if item.isVisible != Self.isShown {
            panel.close()
            item.isVisible = Self.isShown
        }
        updateLabel()
    }

    /// Redraws the label whenever a value it read changes.
    private func followLabel() {
        withObservationTracking { updateLabel() } onChange: { [weak self] in
            Task { @MainActor in self?.followLabel() }
        }
    }

    private func updateLabel() {
        guard let button = item.button else { return }
        let text = live.menuText, awake = tools.awake
        let symbol = switch MenuBarLayout.load().icon(isAwake: awake.isOn && !awake.isPaused, text: text) {
        case .gauge: "gauge.with.dots.needle.50percent"
        case .awake: "cup.and.saucer.fill"
        case nil: nil as String?
        }
        button.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
        button.title = text
        button.imagePosition = button.image == nil ? .noImage : text.isEmpty ? .imageOnly : .imageLeading
        let status = awake.isOn ? awake.status : nil
        button.toolTip = status
        button.setAccessibilityValue([text, status].compactMap(\.self).joined(separator: ", "))
    }

    @objc private func clicked() {
        guard let button = item.button, let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseDown || event.modifierFlags.contains(.control) {
            panel.close()
            // The button still waits for the mouse to come up. A menu opened now would take that event,
            // and the button would miss the next click. The default mode runs again once the click is over.
            RunLoop.main.perform(inModes: [.default]) { [weak self] in
                MainActor.assumeIsolated { self?.showMenu(from: button) }
            }
        } else {
            panel.toggle(below: button)
        }
    }

    /// With a menu set, the item would open it on every click, so it is set for this one only.
    private func showMenu(from button: NSStatusBarButton) {
        tools.refresh()
        item.menu = MenuBarMenu.make(tools: tools)
        button.performClick(nil)
        item.menu = nil
    }
}
