# MacTidy

Native macOS SwiftUI app (macOS 14+, SwiftPM, no `.xcodeproj`) on top of the Mole CLI.

- `Sources/TidyCore`: models, Mole CLI calls, system metrics. No UI. Logic goes here so it can be tested.
- `Sources/MacTidy`: SwiftUI views.

## Commands

- Test: `swift test`
- Build the app: `scripts/build-app.sh`, then `open dist/MacTidy.app`

## Code

- Use native Apple frameworks and modern Swift/SwiftUI APIs. Ask before adding a dependency.
- Keep the macOS 14 target. Put newer APIs behind `#available`.
- Keep state in the narrowest owner. Add a view model only when state outlives a view or needs testing.
- Reuse existing components before creating new ones. Prefer composition over new abstractions.
- Write new tests with Swift Testing. Existing XCTest tests can stay until asked to migrate.

## Project constraints

- Never delete user files without a preview and explicit selection. Move them to the Trash; never delete permanently.
- Never poll `mo status`: each call costs about 2 seconds of CPU. Use `LiveSampler` for live values.
- Pass CLI arguments as an array, never through a shell string.
- Code is GPL-3.0-or-later: start each source file with the SPDX header. Do not use the Mole name or logo as branding.

## Workflow

- Build after each meaningful change. Test critical logic, above all anything that selects or removes files.
- Check UI changes in the running macOS app, not the iOS Simulator.
- Report only what was verified, and say what was not.
- Read only the files and skill references the task needs. No unrelated refactoring.
- Keep summaries short.

## Skills (load only when relevant)

- `swiftui-ui-patterns`: building a new view. `swiftui-pro`: reviewing SwiftUI code.
- `swift-concurrency`: tasks, actors, `Sendable`. `swift-testing-pro`: writing tests.
- If a skill conflicts with this file, this file wins.
