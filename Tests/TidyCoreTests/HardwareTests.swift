// SPDX-License-Identifier: GPL-3.0-or-later
import AppKit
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
        #expect(SensorKey.value([143, 51], type: "ui16", isIntel: false) == 13_199)
        #expect(SensorKey.value([51, 143], type: "ui16", isIntel: true) == 13_199)
        #expect(SensorKey.value([0x18, 0xFC], type: "si16", isIntel: false) == -1000)
        #expect(SensorKey.value([1, 2], type: "ch8*") == nil)
    }

    @Test func averagesPowerOverTheLastSeconds() {
        var power = RecentAverage(window: 10)
        #expect(power.add(10, at: 0) == 10)
        #expect(power.add(20, at: 2) == 15)
        #expect(power.add(40, at: 11) == 30)
        #expect(power.add(nil, at: 12) == nil)
        #expect(power.add(8, at: 13) == 8)
    }

    @Test func batteryPowerFollowsTheCable() {
        #expect(BatteryPower.signed(30, reported: 28, isPluggedIn: true) == 30)
        // The report still says "charging" for up to a minute after unplugging.
        #expect(BatteryPower.signed(12, reported: 28, isPluggedIn: false) == -12)
        // A weak charger can leave the battery draining.
        #expect(BatteryPower.signed(5, reported: -4, isPluggedIn: true) == -5)
        #expect(BatteryPower.signed(nil, reported: -4, isPluggedIn: false) == -4)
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

@Suite struct DeviceSymbolTests {
    @Test func picksTheSymbolOfEachKind() {
        let expected = [
            "Khoa’s AirPods Pro": "airpodspro", "AirPods Max": "airpodsmax", "AirPods": "airpods", "Beats Studio": "headphones",
            "Magic Mouse": "magicmouse", "MX Master Mouse": "computermouse", "Magic Trackpad": "rectangle.and.hand.point.up.left",
            "Magic Keyboard with Touch ID": "keyboard", "iPhone": "iphone", "Apple Watch": "applewatch",
            "DualSense Wireless Controller": "gamecontroller", "Siri Remote": "av.remote", "Speaker X": "dot.radiowaves.left.and.right",
        ]
        for (device, symbol) in expected { #expect(DeviceSymbol.name(for: device) == symbol, "\(device)") }
    }

    @Test func everySymbolExists() {
        for name in ["airpodsmax", "airpodspro", "airpods", "headphones", "magicmouse", "computermouse", "keyboard",
                     "rectangle.and.hand.point.up.left", "iphone", "ipad", "applewatch", "gamecontroller", "av.remote",
                     "dot.radiowaves.left.and.right"] {
            #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name)")
        }
    }
}

@Suite struct SensorHistoryTests {
    @Test func peakForgetsOldReadings() {
        var peak = RecentPeak(window: 300)
        #expect(peak.add(80, at: 0) == 80)
        #expect(peak.add(60, at: 200) == 80)
        #expect(peak.add(55, at: 301) == 60)
    }

    @Test func wifiSignalIsJudgedByStrength() {
        #expect(WiFiSignal(dBm: -45) == .strong)
        #expect(WiFiSignal(dBm: -65) == .fair)
        #expect(WiFiSignal(dBm: -85) == .weak)
    }
}
