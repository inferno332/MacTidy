// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

struct AccessoriesTests {
    private func devices(_ json: String) throws -> [SystemStatus.Device] {
        try JSONDecoder().decode([SystemStatus.Device].self, from: Data(json.utf8))
    }

    @Test func freshReadingsWinAndOldOnesFillIn() throws {
        let status = try devices("""
        [{"name":"Magic Mouse","connected":true,"battery":"40%"},
         {"name":"AirPods","connected":true,"battery":"Right Battery Level: 80%"},
         {"name":"Off","connected":false,"battery":"90%"},
         {"name":"No reading","connected":true,"battery":"N/A"}]
        """)
        let merged = Accessories.merge(status: status, registry: [Accessory(name: "magic mouse", percent: 35)])
        #expect(merged == [Accessory(name: "magic mouse", percent: 35), Accessory(name: "AirPods", percent: 80)])
    }

    @Test func listsAtMostFiveDevices() {
        let registry = (1...8).map { Accessory(name: "Device \($0)", percent: 50) }
        #expect(Accessories.merge(status: [], registry: registry).count == 5)
    }

    @Test func readingTheRegistryDoesNotCrash() {
        _ = Accessories.read()
    }
}
