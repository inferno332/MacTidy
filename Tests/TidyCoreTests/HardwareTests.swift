// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import TidyCore

@Suite struct HardwareTests {
    @Test func readsEveryNumberFormat() {
        #expect(SensorKey.value([0, 0, 0x2A, 0x42], type: "flt ") == 42.5)
        #expect(SensorKey.value([0x2A, 0x80], type: "sp78") == 42.5)
        #expect(SensorKey.value([0xFF, 0x00], type: "sp78") == -1)
        #expect(SensorKey.value([0x1F, 0x40], type: "fpe2") == 2000)
        #expect(SensorKey.value([0, 0, 0x80, 0x7F], type: "flt ") == nil)
        #expect(SensorKey.value([1], type: "sp78") == nil)
        #expect(SensorKey.value([1, 2], type: "ui16") == nil)
    }

    @Test func sensorNamesDependOnTheProcessor() {
        #expect(SensorKey.kind(of: "Tp01", isIntel: false) == .cpu)
        #expect(SensorKey.kind(of: "Tg05", isIntel: false) == .gpu)
        #expect(SensorKey.kind(of: "TC0D", isIntel: false) == nil)
        #expect(SensorKey.kind(of: "Tp0P", isIntel: true) == nil)
        #expect(SensorKey.kind(of: "TC0D", isIntel: true) == .cpu)
        #expect(SensorKey.kind(of: "TC0P", isIntel: true) == nil)
        #expect(SensorKey.kind(of: "TG0D", isIntel: true) == .gpu)
    }

    @Test func shortensChipNames() {
        #expect(ChipName.short("Apple M2 Pro") == "M2 Pro")
        #expect(ChipName.short("Intel(R) Core(TM) i7-8750H CPU @ 2.20GHz") == "Intel Core i7-8750H")
    }

    @Test func makesNoRateAcrossSleep() {
        #expect(SampleGap.seconds(.seconds(2)) == 2)
        #expect(SampleGap.seconds(.seconds(3600)) == nil)
        #expect(SampleGap.seconds(.milliseconds(5)) == nil)
        #expect(SampleGap.seconds(.seconds(-1)) == nil)
    }
}
