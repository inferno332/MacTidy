// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Observation

/// Lets one operation that changes files or apps run at a time. The next one waits,
/// and starts by itself when the one before it is done.
@MainActor @Observable
public final class OperationGate {
    public static let shared = OperationGate()

    public struct Waiting: Identifiable, Equatable, Sendable {
        public let id = UUID()
        public let title: String
    }

    /// The operation that is running.
    public private(set) var current: String?
    public private(set) var waiting: [Waiting] = []
    @ObservationIgnored private var entries: [Waiting.ID: CheckedContinuation<Bool, Never>] = [:]

    @ObservationIgnored private var idleWaiters: [CheckedContinuation<Void, Never>] = []

    public init() {}

    /// Returns once nothing runs and nothing waits.
    public func waitUntilIdle() async {
        guard current != nil else { return }
        await withCheckedContinuation { idleWaiters.append($0) }
    }

    /// Nil when the user cancelled it before it started.
    @discardableResult
    public func run<Value>(_ title: String, _ work: @MainActor () async -> Value) async -> Value? {
        guard await enter(title) else { return nil }
        defer { startNext() }
        return await work()
    }

    /// Only an operation that has not started can be cancelled.
    public func cancel(_ id: Waiting.ID) {
        waiting.removeAll { $0.id == id }
        entries.removeValue(forKey: id)?.resume(returning: false)
    }

    private func enter(_ title: String) async -> Bool {
        guard current != nil else {
            current = title
            return true
        }
        let entry = Waiting(title: title)
        return await withCheckedContinuation {
            waiting.append(entry)
            entries[entry.id] = $0
        }
    }

    /// Hands over directly, so nothing can slip in between.
    private func startNext() {
        guard !waiting.isEmpty else {
            current = nil
            idleWaiters.forEach { $0.resume() }
            idleWaiters = []
            return
        }
        let next = waiting.removeFirst()
        current = next.title
        entries.removeValue(forKey: next.id)?.resume(returning: true)
    }
}
