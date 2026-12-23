// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

extension Date {
    /// "yesterday", "2 weeks ago": for the middle of a sentence. The system's Vietnamese words
    /// for the last days start with a capital, even when told they are not at the start.
    public func relativeInSentence(locale: Locale = .current) -> String {
        var style = RelativeFormatStyle(presentation: .named)
        style.locale = locale
        let text = style.format(wholeMonths(until: .now))
        return text.prefix(1).lowercased(with: locale) + text.dropFirst()
    }

    /// The system rounds: five and a half months read as "6 months ago", next to a list of
    /// apps not used in 6 months that leaves the app out. Only whole months and years count here.
    private func wholeMonths(until now: Date) -> Date {
        let calendar = Calendar.current
        let past = calendar.dateComponents([.year, .month], from: self, to: now)
        guard let years = past.year, let months = past.month, years > 0 || months > 0 else { return self }
        return calendar.date(byAdding: years > 0 ? .year : .month, value: years > 0 ? -years : -months, to: now) ?? self
    }
}
