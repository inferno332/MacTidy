// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import IOKit.ps

/// Tells when the power source or the battery level changes.
@MainActor
final class AwakePower {
    private var source: CFRunLoopSource?
    private let onChange: @MainActor () -> Void

    init(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        let context = Unmanaged.passUnretained(self).toOpaque()
        source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let watcher = Unmanaged<AwakePower>.fromOpaque(context).takeUnretainedValue()
            // The source runs on the main run loop.
            MainActor.assumeIsolated { watcher.onChange() }
        }, context)?.takeRetainedValue()
        if let source { CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode) }
    }

    /// Call before dropping the watcher, so no callback finds it gone.
    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode) }
        source = nil
    }

    /// Nil on a Mac without a battery.
    static func battery() -> (percent: Int, isOnBattery: Bool)? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        let isOnBattery = (IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?) == kIOPSBatteryPowerValue
        for source in list {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = details[kIOPSCurrentCapacityKey] as? Int,
                  let full = details[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
            return (current * 100 / full, isOnBattery)
        }
        return nil
    }
}
