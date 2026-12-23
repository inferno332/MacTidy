// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import RolyCore

@MainActor
struct OperationGateTests {
    private let gate = OperationGate()

    /// Holds the gate until `release` is called.
    private func hold() async -> (task: Task<Void, Never>, release: () -> Void) {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        let task = Task { _ = await gate.run("first") { for await _ in stream {} } }
        while gate.current == nil { await Task.yield() }
        return (task, { continuation.finish() })
    }

    private func wait(for count: Int) async { while gate.waiting.count != count { await Task.yield() } }

    @Test func runsWaitingOperationsOneByOneInOrder() async {
        let first = await hold()
        var log: [String] = []
        let second = Task { await gate.run("second") { log.append("second"); await Task.yield(); log.append("second done") } }
        await wait(for: 1)
        let third = Task { await gate.run("third") { log.append("third") } }
        await wait(for: 2)
        #expect(gate.current == "first")
        #expect(log.isEmpty)
        first.release()
        _ = await (first.task.value, second.value, third.value)
        #expect(log == ["second", "second done", "third"])
        #expect(gate.current == nil)
    }

    @Test func isIdleOnlyWhenNothingRunsOrWaits() async {
        await gate.waitUntilIdle()
        let first = await hold()
        var log: [String] = []
        let second = Task { await gate.run("second") { log.append("second") } }
        await wait(for: 1)
        let idle = Task { await gate.waitUntilIdle(); log.append("idle") }
        await Task.yield()
        first.release()
        _ = await (first.task.value, second.value, idle.value)
        #expect(log == ["second", "idle"])
    }

    @Test func cancelledOperationNeverRuns() async {
        let first = await hold()
        var didRun = false
        let second = Task { await gate.run("second") { didRun = true } }
        await wait(for: 1)
        gate.cancel(gate.waiting[0].id)
        #expect(await second.value == nil)
        first.release()
        await first.task.value
        #expect(!didRun)
        #expect(gate.current == nil)
    }
}
