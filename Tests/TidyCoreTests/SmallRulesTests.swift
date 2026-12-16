// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
@testable import TidyCore

struct SmallRulesTests {
    @Test func convertsTemperatures() {
        #expect(Temperature.degrees(38.6, fahrenheit: false) == 39)
        #expect(Temperature.degrees(100, fahrenheit: true) == 212)
    }

    @Test func tellsAboutALowBatteryOncePerCharge() {
        var alert = AccessoryAlert()
        func mouse(_ percent: Int) -> [Accessory] { [Accessory(name: "Mouse", percent: percent)] }
        #expect(alert.due(mouse(40)).isEmpty)
        #expect(alert.due(mouse(20)).map(\.name) == ["Mouse"])
        #expect(alert.due(mouse(12)).isEmpty)
        // A little charge is not a new episode.
        #expect(alert.due(mouse(25)).isEmpty && alert.due(mouse(19)).isEmpty)
        #expect(alert.due(mouse(90)).isEmpty)
        #expect(alert.due(mouse(15)).count == 1)
    }

    @Test(arguments: [("/a/clip.MOV", FileKind.video), ("/a/llama.gguf", .model), ("/a/Xcode.dmg", .diskImage), ("/a/old.zip", .archive),
                      ("/a/scan.pdf", .document), ("/a/photo.heic", .image), ("/a/noending", .other)])
    func sortsFilesByKind(path: String, kind: FileKind) { #expect(FileKind(path: path) == kind) }
}
