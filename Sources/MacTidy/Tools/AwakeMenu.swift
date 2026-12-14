// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

struct AwakeMenu: View {
    let awake: KeepAwake

    var body: some View {
        if awake.isOn {
            Button("Turn Off", action: awake.stop)
        } else {
            Menu("Turn On") {
                ForEach([30, 60, 120, 300], id: \.self) { minutes in
                    Button(minutes < 60 ? "\(minutes) min" : "\(minutes / 60) hr") { awake.start(minutes: minutes) }
                }
                Divider()
                Button("Until I Turn It Off") { awake.start(minutes: nil) }
            }
            .fixedSize()
        }
    }
}
