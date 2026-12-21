// SPDX-License-Identifier: GPL-3.0-or-later
import XCTest
@testable import RolyCore

final class RolyCoreTests: XCTestCase {
    func testReportDecodesAndSortsBySize() throws {
        let json = #"{"scan_status":"partial","path":"/x","total_size":7,"entries":[{"name":"s","path":"/x/s","size":2,"is_dir":true,"scan_status":"unavailable"},{"name":"b","path":"/x/b","size":5,"is_dir":false}]}"#
        let report = try MoleJSON.decode(DiskReport.self, from: Data(json.utf8))
        XCTAssertEqual(report.entriesBySize.map(\.name), ["b", "s"])
        XCTAssertEqual(report.scanStatus, .partial)
        XCTAssertEqual(report.entriesBySize[1].scanStatus, .unavailable)
    }

    func testStatusToleratesMissingCollectors() throws {
        let status = try MoleJSON.decode(SystemStatus.self, from: Data(#"{"health_score":90}"#.utf8))
        XCTAssertEqual(status.healthScore, 90)
        XCTAssertNil(status.topProcesses)
    }

    func testLiveSampler() async throws {
        var sampler = LiveSampler()
        XCTAssertNil(sampler.sample().cpuPercent)
        var sample = sampler.sample()
        for _ in 0..<15 where sample.cpuPercent == nil {
            try await Task.sleep(for: .milliseconds(200))
            sample = sampler.sample()
        }
        XCTAssertTrue((0...100).contains(try XCTUnwrap(sample.cpuPercent)))
        for usage in [try XCTUnwrap(sample.memory), try XCTUnwrap(sample.disk)] {
            XCTAssertTrue(usage.used > 0 && usage.used <= usage.total)
        }
    }

    func testFailureCarriesExitCodeAndMessage() async {
                do {
            _ = try await CommandRunner.run(URL(filePath: "/bin/sh"), ["-c", "echo boom >&2; exit 3"])
            XCTFail("expected an error")
        } catch let CommandError.failed(_, code, message) {
            XCTAssertEqual(code, 3)
            XCTAssertEqual(message, "boom")
        } catch { XCTFail("unexpected: \(error)") }
    }

    func testCancellationStopsTheChild() async {
        let task = Task { try await CommandRunner.run(URL(filePath: "/bin/sleep"), ["20"]) }
        try? await Task.sleep(for: .milliseconds(300))
        let start = Date()
        task.cancel()
        _ = await task.result
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
    }

    func testInstalledMole() async throws {
        guard let cli = try? MoleCLI.locate() else { throw XCTSkip("Mole CLI is not installed") }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data(count: 5).write(to: folder.appendingPathComponent("có dấu cách.txt"))
        let report = try await cli.analyze(folder)
        XCTAssertEqual(report.entriesBySize.map(\.name), ["có dấu cách.txt"])
        let status = try await cli.status()
        XCTAssertNotNil(status.healthScore)
    }
}
