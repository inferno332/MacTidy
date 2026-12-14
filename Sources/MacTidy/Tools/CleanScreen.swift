// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// Covers every screen in black and swallows key presses, so the display and
/// keyboard can be wiped. Escape ends it, and so does a two minute limit.
@MainActor
final class CleanScreen {
    static let shared = CleanScreen()
    private var windows: [NSWindow] = []
    private var monitor: Any?
    private var limit: Task<Void, Never>?
    private init() {}

    private final class Cover: NSWindow {
        override var canBecomeKey: Bool { true }
    }

    func start() {
        guard windows.isEmpty else { return }
        windows = NSScreen.screens.map { screen in
            let cover = Cover(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            cover.isReleasedWhenClosed = false
            cover.level = .screenSaver
            cover.backgroundColor = .black
            cover.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            cover.contentView = NSHostingView(rootView: CleanScreenHint())
            cover.setFrame(screen.frame, display: true)
            return cover
        }
        NSApp.activate()
        windows.forEach { $0.orderFrontRegardless() }
        windows.first?.makeKey()
        NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching]
        NSCursor.hide()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel]) { event in
            let isEscape = event.type == .keyDown && event.keyCode == 53
            if isEscape { MainActor.assumeIsolated { CleanScreen.shared.stop() } }
            return nil
        }
        limit = Task { [weak self] in
            try? await Task.sleep(for: .seconds(120))
            if !Task.isCancelled { self?.stop() }
        }
    }

    func stop() {
        guard !windows.isEmpty else { return }
        limit?.cancel()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        NSCursor.unhide()
        NSApp.presentationOptions = []
        windows.forEach { $0.close() }
        windows = []
    }
}

private struct CleanScreenHint: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "sparkles").font(.largeTitle)
            Text("Wipe the screen and keyboard. Press Esc to exit.")
            Text("Exits by itself after 2 minutes.").font(.callout)
        }
        .foregroundStyle(.white.opacity(0.35))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .environment(\.colorScheme, .dark)
    }
}
