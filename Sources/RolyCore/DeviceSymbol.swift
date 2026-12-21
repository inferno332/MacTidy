// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum DeviceSymbol {
    /// The SF Symbol for an accessory, judged by the name it reports.
    public static func name(for device: String) -> String {
        let name = device.lowercased()
        let rules: [(words: [String], symbol: String)] = [
            (["airpods max"], "airpodsmax"), (["airpods pro"], "airpodspro"), (["airpods"], "airpods"),
            (["headphone", "headset", "beats", "buds"], "headphones"),
            (["magic mouse"], "magicmouse"), (["mouse"], "computermouse"),
            (["trackpad"], "rectangle.and.hand.point.up.left"),
            (["keyboard"], "keyboard"),
            (["iphone"], "iphone"), (["ipad"], "ipad"), (["watch"], "applewatch"),
            (["controller", "gamepad", "dualsense", "dualshock", "joy-con"], "gamecontroller"),
            (["remote"], "av.remote"),
        ]
        return rules.first { $0.words.contains(where: name.contains) }?.symbol ?? "dot.radiowaves.left.and.right"
    }
}
