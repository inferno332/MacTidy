// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Which installed apps were checked and are current, and which have nothing to check.
public enum UpdateCoverage {
    /// An app that names where its updates come from.
    static func hasOwnSource(_ app: InstalledApp) -> Bool {
        app.isAppStore || app.feedURL != nil || app.electronFeed != nil
    }

    /// Apps whose source answered and found nothing newer. Homebrew counts only when its own check worked.
    public static func upToDate(apps: [InstalledApp], check: UpdateCheck, homebrewAnswered: Bool) -> [InstalledApp] {
        let reported = Set(check.updates.compactMap(\.app?.path))
        return apps.filter { app in
            (hasOwnSource(app) || (app.isHomebrew && homebrewAnswered))
                && !check.failed.contains(app.name) && !reported.contains(app.url.path)
        }
    }

    /// No App Store receipt, no update feed and no Homebrew record: only the app itself can tell.
    public static func withoutSource(apps: [InstalledApp]) -> [InstalledApp] {
        apps.filter { !hasOwnSource($0) && !$0.isHomebrew }
    }
}
