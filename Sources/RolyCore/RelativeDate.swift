// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

extension Date {
    /// "yesterday", "2 weeks ago": for the middle of a sentence. The system's Vietnamese words
    /// for the last days start with a capital, even when told they are not at the start.
    public func relativeInSentence(locale: Locale = .current) -> String {
        var style = RelativeFormatStyle(presentation: .named)
        style.locale = locale
        let text = style.format(self)
        return text.prefix(1).lowercased(with: locale) + text.dropFirst()
    }
}
