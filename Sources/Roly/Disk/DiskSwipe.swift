// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
import SwiftUI

/// Two-finger swipes to the previous and next folder, as in Finder. Follows the "Swipe between pages" setting of macOS.
struct DiskSwipe: ViewModifier {
    let model: DiskModel
    @State private var monitor: Any?

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard monitor == nil else { return }
                let model = model
                // The first movement of a gesture decides whether it is a swipe or a scroll.
                var isUndecided = false
                monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
                    if event.phase == .began { isUndecided = true }
                    let (across, down) = (abs(event.scrollingDeltaX), abs(event.scrollingDeltaY))
                    guard isUndecided, across + down > 0 else { return event }
                    isUndecided = false
                    if across > down, NSEvent.isSwipeTrackingFromScrollEventsEnabled { Self.track(event, model) }
                    return event
                }
            }
            .onDisappear {
                monitor.map(NSEvent.removeMonitor)
                monitor = nil
            }
    }

    private nonisolated static func track(_ event: NSEvent, _ model: DiskModel) {
        let number = event.windowNumber
        let limits: (min: CGFloat, max: CGFloat)? = MainActor.assumeIsolated {
            // A sheet or a preview in front keeps its own scrolling.
            guard number == NSApp.mainWindow?.windowNumber, !model.isMoving else { return nil }
            return (model.canGoForward ? -1 : 0, model.canGoBack ? 1 : 0)
        }
        guard let limits, limits.min < limits.max else { return }
        event.trackSwipeEvent(options: .lockDirection, dampenAmountThresholdMin: limits.min, max: limits.max) { amount, phase, _, _ in
            // Ended means the fingers lifted far enough; a swipe that was taken back is cancelled instead.
            guard phase == .ended else { return }
            MainActor.assumeIsolated { if amount > 0 { model.back() } else if amount < 0 { model.forward() } }
        }
    }
}
