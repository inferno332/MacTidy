// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import ApplicationServices

/// Takes keys before any app sees them, including brightness, volume and function keys.
/// Needs the Accessibility permission. When it cannot start, or macOS switches it off,
/// the covers still work: Clean Screen then only holds back the keys the app itself receives.
@MainActor
final class KeyboardTap {
    /// Gets the kind of key event, its key code and whether it repeats. Answers whether to hold the event back.
    typealias Handler = @MainActor (_ type: CGEventType, _ keyCode: UInt16, _ isRepeat: Bool) -> Bool

    private static let systemDefined = CGEventType(rawValue: 14)!
    private let handler: Handler
    private var port: CFMachPort?
    private var source: CFRunLoopSource?

    init(handler: @escaping Handler) { self.handler = handler }

    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// Shows the system's Accessibility prompt. Only the setting that needs it calls this.
    static func askForPermission() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    /// False when there is no permission or macOS refused the tap.
    @discardableResult
    func start() -> Bool {
        guard port == nil, Self.isAllowed else { return port != nil }
        let types: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, Self.systemDefined]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: tapCallback, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.port = port
        self.source = source
        return true
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port { CGEvent.tapEnable(tap: port, enable: false) }
        source = nil
        port = nil
    }

    fileprivate func handle(_ type: CGEventType, _ keyCode: UInt16, _ isRepeat: Bool) -> Bool {
        // macOS switches a slow or idle tap off. Turn it on again, and let this event through.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return false
        }
        return handler(type, keyCode, isRepeat)
    }
}

private func tapCallback(
    _ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent, _ info: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let info else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<KeyboardTap>.fromOpaque(info).takeUnretainedValue()
    let code = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
    let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
    // The tap runs on the main run loop.
    let hold = MainActor.assumeIsolated { tap.handle(type, code, isRepeat) }
    return hold ? nil : Unmanaged.passUnretained(event)
}
