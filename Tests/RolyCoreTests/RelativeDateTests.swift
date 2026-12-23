// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
@testable import RolyCore

struct RelativeDateTests {
    @Test(arguments: ["vi", "en"], [0, 1, 2, 7, 30])
    func startsWithASmallLetterOrADigit(language: String, days: Int) throws {
        let text = Date.now.addingTimeInterval(Double(-days) * 86_400).relativeInSentence(locale: Locale(identifier: language))
        let first = try #require(text.first)
        #expect(!first.isUppercase, "\(text)")
    }

    @Test func namesYesterday() {
        let text = Date.now.addingTimeInterval(-86_400).relativeInSentence(locale: Locale(identifier: "en"))
        #expect(text == "yesterday")
    }

    @Test(arguments: [(170, "5 months ago"), (190, "6 months ago"), (590, "last year")])
    func countsOnlyWholeMonthsAndYears(days: Int, expected: String) {
        let text = Date.now.addingTimeInterval(Double(-days) * 86_400).relativeInSentence(locale: Locale(identifier: "en"))
        #expect(text == expected)
    }
}
