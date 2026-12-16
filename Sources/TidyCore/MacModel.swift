// SPDX-License-Identifier: GPL-3.0-or-later
import Darwin

public enum MacModel {
    /// Such as "Mac17,2". The same for every Mac of the kind, so it identifies nobody.
    public static let identifier: String = {
        var text = [CChar](repeating: 0, count: 64), size = 64
        guard sysctlbyname("hw.model", &text, &size, nil, 0) == 0 else { return "Mac" }
        return String(decoding: text.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }()
}
