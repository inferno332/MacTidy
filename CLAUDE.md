# Roly

Native macOS SwiftUI app (macOS 14+, SwiftPM, no `.xcodeproj`) on top of the Mole CLI.

- `Sources/RolyCore`: models, Mole CLI calls, system metrics. No UI. Logic goes here so it can be tested.
- `Sources/RolyArt`: Roly and module pixel art / illustrations. No app logic.
- `Sources/Roly`: SwiftUI views.

## Commands

- Build and test: `scripts/check.sh` (prints only errors and the result; full log in `.build/check.log`)
- Build the app: `scripts/build-app.sh`, then `open dist/Roly.app`

## Code

- Use native Apple frameworks and modern Swift/SwiftUI APIs. Ask before adding a dependency.
- Keep the macOS 14 target. Put newer APIs behind `#available`.
- Keep state in the narrowest owner. Add a view model only when state outlives a view or needs testing.
- Reuse existing components before creating new ones. Prefer composition over new abstractions.
- Write new tests with Swift Testing. Existing XCTest tests can stay until asked to migrate.

## Text

- Write visible text in English in the code. Where a plain `String` is needed, use `String(localized:)`.
- Add the Vietnamese text to `Localization/Localizable.xcstrings`. `scripts/build-app.sh` fails when one is missing.

## Project constraints

- Never delete user files without a preview and explicit selection. Move them to the Trash; never delete permanently.
- Never poll `mo status`: each call costs about 2 seconds of CPU. Use `LiveSampler` for live values.
- Pass CLI arguments as an array, never through a shell string.
- Code is GPL-3.0-or-later: start each source file with the SPDX header. Do not use the Mole name or logo as branding.

## Keep context small

- Run `scripts/check.sh` instead of raw `swift build` or `swift test`. Read the log only when it fails.
- Read files with the Read tool, only the lines needed. The rtk hook shortens `cat` and `grep`, which leads to reading twice.
- Screenshots: finish the edits first, then check only the pages that changed, once each, at `scale` 0.5. Use full size or zoom only for a detail. Use a second appearance only when colours changed.
- Do not print whole logs, transcripts, JSON or skill folders. Filter them first.

## Workflow

- Build after each meaningful change. Test critical logic, above all anything that selects or removes files.
- Check UI changes in the running macOS app, not the iOS Simulator.
- Report only what was verified, and say what was not.
- Read only the files and skill references the task needs. No unrelated refactoring.
- Keep summaries short.

## Skills (load only when relevant)

- `mac-design`: layout and look of a window, toolbar, menu or settings. Skip its macOS 26+ APIs unless behind `#available`, and skip skills it names that are not installed.
- `swiftui-ui-patterns`: building a new view. `swiftui-pro`: reviewing SwiftUI code.
- `swift-concurrency`: tasks, actors, `Sendable`. `swift-testing-pro`: writing tests.
- If a skill conflicts with this file, this file wins.
