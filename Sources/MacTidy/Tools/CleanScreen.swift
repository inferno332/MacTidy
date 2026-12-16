// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI
import TidyCore

/// What the covers show: how long Esc has been held, and when it ends anyway.
@MainActor @Observable
final class CleanScreenState {
    var isHolding = false
    let ends: Date
    let started = Date.now
    init(ends: Date) { self.ends = ends }
}

/// Covers every screen in black and swallows key presses, so the display and
/// keyboard can be wiped. Holding Esc ends it, and so does the time limit, which
/// no choice can lift. Neither depends on the key tap, so every way out gives the keyboard back.
@MainActor
final class CleanScreen {
    static let shared = CleanScreen()
    static let holdSeconds = 1.5
    private static let escape: UInt16 = 53
    private var windows: [NSWindow] = []
    private var state: CleanScreenState?
    private var monitor: Any?
    private var tap: KeyboardTap?
    private var screenObserver: Any?
    private var limit: Task<Void, Never>?
    private var hold: Task<Void, Never>?
    private var release: Task<Void, Never>?
    private init() {}

    private final class Cover: NSWindow {
        override var canBecomeKey: Bool { true }
    }

    /// Ends after the time the user chose. The tap, when allowed, also holds back brightness, volume and function keys.
    func start() {
        guard windows.isEmpty else { return }
        endMonitoring()
        let seconds = ((UserDefaults.standard.object(forKey: "cleanScreenDuration") as? Int).flatMap(CleanScreenDuration.init) ?? .twoMinutes).limit
        let state = CleanScreenState(ends: .now.addingTimeInterval(seconds))
        self.state = state
        makeCovers()
        NSApp.activate()
        NSApp.presentationOptions = [.hideDock, .hideMenuBar, .disableProcessSwitching]
        NSCursor.hide()
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .keyUp, .leftMouseDown, .rightMouseDown, .scrollWheel]
        ) { event in
            let isKey = event.type == .keyDown || event.type == .keyUp
            let (isDown, code, isRepeat) = (event.type == .keyDown, isKey ? event.keyCode : 0, isKey && event.isARepeat)
            let swallow = MainActor.assumeIsolated {
                isKey ? CleanScreen.shared.shouldSwallowKey(isDown: isDown, code, isRepeat) : !CleanScreen.shared.windows.isEmpty
            }
            return swallow ? nil : event
        }
        tap = KeyboardTap { type, code, isRepeat in
            switch type {
            case .keyDown, .keyUp: CleanScreen.shared.shouldSwallowKey(isDown: type == .keyDown, code, isRepeat)
            default: !CleanScreen.shared.windows.isEmpty
            }
        }
        tap?.start()
        // A display plugged in meanwhile would stay uncovered.
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated { CleanScreen.shared.makeCovers() } }
        limit = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { self?.stop() }
        }
    }

    func stop() { stop(waitingForEscape: false) }

    /// After Esc was held, its release would reach the app behind. It is
    /// swallowed too, but only for a moment, so nothing stays locked.
    private func stop(waitingForEscape: Bool) {
        guard !windows.isEmpty else { return }
        limit?.cancel()
        hold?.cancel()
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        screenObserver = nil
        NSCursor.unhide()
        NSApp.presentationOptions = []
        windows.forEach { $0.close() }
        windows = []
        state = nil
        guard waitingForEscape else { return endMonitoring() }
        release = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { self?.endMonitoring() }
        }
    }

    private func endMonitoring() {
        release?.cancel()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        tap?.stop()
        tap = nil
    }

    private func shouldSwallowKey(isDown: Bool, _ code: UInt16, _ isRepeat: Bool) -> Bool {
        let isEscape = code == Self.escape
        if windows.isEmpty {
            if isEscape && !isDown { endMonitoring() }
            return true
        }
        if isEscape {
            if isDown { if !isRepeat { beginHold() } } else { cancelHold() }
        }
        return true
    }

    private func beginHold() {
        state?.isHolding = true
        hold = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.holdSeconds))
            if !Task.isCancelled { self?.stop(waitingForEscape: true) }
        }
    }

    private func cancelHold() {
        hold?.cancel()
        state?.isHolding = false
    }

    private func makeCovers() {
        guard let state else { return }
        windows.forEach { $0.close() }
        windows = NSScreen.screens.map { screen in
            let cover = Cover(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            cover.isReleasedWhenClosed = false
            cover.level = .screenSaver
            cover.backgroundColor = .black
            cover.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            cover.contentView = NSHostingView(rootView: CleanScreenHint(state: state))
            cover.setFrame(screen.frame, display: true)
            return cover
        }
        windows.forEach { $0.orderFrontRegardless() }
        windows.first?.makeKey()
    }
}

private struct CleanScreenHint: View {
    let state: CleanScreenState

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle().stroke(.white.opacity(0.15), lineWidth: 4)
                Circle().trim(from: 0, to: state.isHolding ? 1 : 0)
                    .stroke(.white.opacity(0.6), style: .init(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(state.isHolding ? .linear(duration: CleanScreen.holdSeconds) : .easeOut(duration: 0.2), value: state.isHolding)
                Image(systemName: "sparkles").font(.title)
            }
            .frame(width: 64, height: 64)
            Text("Wipe the screen and keyboard. Hold Esc to exit.")
            Text("Ends in \(Text(timerInterval: state.started...state.ends, countsDown: true))").font(.callout).monospacedDigit()
        }
        .foregroundStyle(.white.opacity(0.4))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        .environment(\.colorScheme, .dark)
    }
}
