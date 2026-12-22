<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Roly icon">
</p>

<h1 align="center">Roly</h1>

<p align="center">
  A native macOS app that cleans up and monitors your Mac, built with SwiftUI on top of the Mole CLI.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="License: GPL-3.0-or-later" src="https://img.shields.io/badge/license-GPL--3.0--or--later-blue">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/overview-dark.jpg">
    <img src="docs/screenshots/overview.jpg" width="860" alt="The Overview page on a torn cold-press cotton sheet with live CPU, GPU, memory, disk, and fan readings beside Roly's studio scene">
  </picture>
</p>

<table>
  <tr>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/clean-up-dark.jpg">
        <img src="docs/screenshots/clean-up.jpg" alt="The Clean Up page with interactive parcel tags on Roly's cutting mat">
      </picture>
    </td>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/uninstall-apps-dark.jpg">
        <img src="docs/screenshots/uninstall-apps.jpg" alt="The Uninstall Apps page with quick picks and byte-weighted parcel pins">
      </picture>
    </td>
  </tr>
  <tr>
    <td align="center">Clean Up</td>
    <td align="center">Uninstall Apps</td>
  </tr>
  <tr>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/disk-usage-dark.jpg">
        <img src="docs/screenshots/disk-usage.jpg" alt="The Disk Usage page with the 7-layer sculpted torn-paper cenote well and quick-scan locations">
      </picture>
    </td>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/processes-dark.jpg">
        <img src="docs/screenshots/processes.jpg" alt="The Processes page expanded into a wide multi-column table with Roly peeking from the torn right margin">
      </picture>
    </td>
  </tr>
  <tr>
    <td align="center">Disk Usage</td>
    <td align="center">Processes</td>
  </tr>
  <tr>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/updates-dark.jpg">
        <img src="docs/screenshots/updates.jpg" alt="The Updates page with available app and CLI updates beside Roly's parcel table">
      </picture>
    </td>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/startup-items-dark.jpg">
        <img src="docs/screenshots/startup-items.jpg" alt="The Startup Items page beside Roly's walnut-and-brass instrument workbench">
      </picture>
    </td>
  </tr>
  <tr>
    <td align="center">Updates</td>
    <td align="center">Startup Items</td>
  </tr>
  <tr>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/maintenance-dark.jpg">
        <img src="docs/screenshots/maintenance.jpg" alt="The Maintenance page with quick repairs beside Roly's instrument bench">
      </picture>
    </td>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/tools-dark.jpg">
        <img src="docs/screenshots/tools.jpg" alt="The Tools page with network speed test and local utilities beside Roly's workbench">
      </picture>
    </td>
  </tr>
  <tr>
    <td align="center">Maintenance</td>
    <td align="center">Tools</td>
  </tr>
</table>

Roly never deletes anything permanently. Files go to the Trash only after you preview, select and confirm them, and the History page can put them back. Each page sits on a continuous cold-press cotton sheet (or matte charcoal rag in Dark Mode) with real-data interactive gouache studio stages and a sliding sheet toggle for wide multi-column tables.

## Contents

- [Features](#features)
- [Install](#install)
- [First launch](#first-launch)
- [Build from source](#build-from-source)
- [Make a release](#make-a-release)
- [Project layout](#project-layout)
- [Languages](#languages)
- [Limitations](#limitations)
- [Contributing](#contributing)
- [License](#license)

## Features

| Page | What it does |
| --- | --- |
| Overview | Shows what needs attention alongside a 5-metric live strip (CPU, GPU, memory, disk, fan), the heaviest apps, and a Workshop Ledger with links to every module. Includes a companion menu bar panel with quick controls and an optional alert when the disk is almost full. |
| Clean Up | Finds caches, logs, build folders, installers, duplicate files, large files you have not used in a long time, data left by removed apps, and old Claude Code, Codex and Cursor sessions. You can search, sort and preview before selecting, and keep an always-skip list. |
| Uninstall Apps | Removes one or more apps with their data, or only the data. Shows quick picks for apps unused in 6+ months and large apps, filters with scoped counts, skips running apps, finds apps kept outside the Applications folders, and lists Homebrew command line tools with the command that removes them. |
| Processes | Lists your own processes with memory, CPU and power use. You can search, quit or force quit them. |
| Startup Items | Turns your background tasks on or off, removes broken items and notifies you about new ones. Also shows the background items built into apps. |
| Updates | Covers Homebrew (one at a time or all), the App Store and apps that use Sparkle. You can skip updates and read release notes when the source has a release page. |
| Tools | Keeps the Mac awake, cleans the screen, hides desktop icons, ejects external disks, tests network speed and shows which apps use the network. |
| Disk Usage | Treemap and list view, Quick Look with the space bar, large files grouped by kind and last use. Swipe with two fingers to go back and forward. |
| Maintenance | Resets Quick Look, DNS, the "Open With" menu, AirDrop, the clipboard, the keyboard menu, Finder, the Dock and a few more. |
| History | Restores a whole group or single items that were moved to the Trash, even if Roly quit partway through. |

## Install

### Requirements

- macOS 14 Sonoma or later, on Apple silicon or Intel.
- [Mole](https://github.com/tw93/Mole), the command line tool Roly uses to find cleanable files:

  ```bash
  brew install mole
  ```

  Without Mole, Roly still runs, but the cache and build folder search, the Disk Usage page and battery health are unavailable.

### Download

1. Open the [Releases](https://github.com/inferno332/Roly/releases) page and download `Roly-<version>.dmg` (or the `.zip`).
2. Open the DMG and drag Roly into Applications.
3. Optional: check the download against the `.sha256` file from the same release.

   ```bash
   shasum -a 256 -c Roly-0.5.0.sha256
   ```

## First launch

Release builds are not notarized by Apple, so macOS blocks the first launch with a message that it cannot check the app for malware. To open it anyway:

1. Try to open Roly once, then close the warning.
2. Go to System Settings > Privacy & Security, scroll to Security, and click Open Anyway next to Roly.
3. Confirm with your password or Touch ID.

If you prefer the terminal, this removes the quarantine flag from the copy you installed:

```bash
xattr -dr com.apple.quarantine /Applications/Roly.app
```

From 0.1.2 on, Roly updates itself. It checks GitHub once a day and asks before installing, unless you turn on automatic installs. You can change this or check now under Settings > General > Updates, or with Roly > Check for Updates. Copies of 0.1.0 and 0.1.1 have to be replaced by hand once.

Some caches live in folders that macOS protects. To let Roly see them, add it under System Settings > Privacy & Security > Full Disk Access. Everything else works without that permission.

## Build from source

You need Xcode with Swift 6 (the command line tools are enough for `swift build`, but `xcstringstool` and `codesign` come with Xcode). The project is a Swift package, so there is no `.xcodeproj`.

```bash
git clone https://github.com/inferno332/Roly.git
```

```bash
cd Roly
```

Build and run the tests. The script prints only errors and the result; the full log is in `.build/check.log`.

```bash
scripts/check.sh
```

Build the app bundle into `dist/Roly.app` and open it:

```bash
scripts/build-app.sh
```

```bash
open dist/Roly.app
```

`build-app.sh` also fails if a visible string has no Vietnamese translation.

### Signing for local use

macOS ties folder permissions to the app's signature. An ad hoc signature changes with every build, so macOS asks for permissions again after each rebuild. To avoid that, create a self-signed code signing certificate named `Roly Dev` in Keychain Access (Certificate Assistant > Create a Certificate, type Code Signing). The build script uses it when it exists. To use another certificate, set `SIGN_IDENTITY`:

```bash
SIGN_IDENTITY="My Certificate" scripts/build-app.sh
```

## Make a release

Roly updates itself with [Sparkle](https://sparkle-project.org). Each release needs a higher version and build number, a zip signed with the update key, and a new `appcast.xml` on `main`.

1. Raise `version` and `build` at the top of `scripts/build-app.sh`. Sparkle compares the build number, so it must go up every time.
2. Build and pack the release. An optional HTML file becomes the release notes in the update window.

   ```bash
   scripts/package.sh
   ```

   This writes `Roly-<version>.dmg`, `Roly-<version>.zip` and `Roly-<version>.sha256` to `dist/`, and rewrites `appcast.xml`. The script signs the zip with the private key that Sparkle's `generate_keys` stored in your login Keychain.

3. Publish the files, so the download link in the appcast works:

   ```bash
   gh release create v0.1.2 dist/Roly-0.1.2.dmg dist/Roly-0.1.2.zip dist/Roly-0.1.2.sha256 --title "Roly 0.1.2" --generate-notes
   ```

4. Commit `appcast.xml` and merge it into `main`. Installed copies find the update on their next check.

The public half of the key is `SUPublicEDKey` in `scripts/build-app.sh`. If the private key is lost, installed copies cannot verify new updates, so keep a backup:

```bash
.build/artifacts/sparkle/Sparkle/bin/generate_keys -x sparkle-private-key.txt
```

Store that file somewhere safe and never commit it.

## Project layout

```
Sources/RolyCore     Models, Mole CLI calls and system metrics. No UI, so it can be tested.
Sources/RolyArt      Torn cotton studio plates and interactive stages. No app logic.
Sources/Roly         SwiftUI views.
Tests/               Swift Testing and XCTest suites.
Localization/        Localizable.xcstrings with the Vietnamese translation.
Resources/           App icon.
scripts/             check.sh, build-app.sh, package.sh and helpers.
docs/                Design notes.
```

## Languages

English is the primary language and Vietnamese is available as a translation. Roly follows the macOS language and falls back to English. To change it for Roly only, go to System Settings > General > Language & Region > Applications.

Text in the code is in English. Translations live in `Localization/Localizable.xcstrings`.

## Limitations

- Apps owned by root may not be removable, and system services are view only.
- Uninstalling an app installed with Homebrew does not remove Homebrew's record of it.
- There are no controls for fans, charge limit or external display brightness, because macOS has no public API for them.
- Data from removed apps is matched by developer name, so review it before selecting.
- Some caches need Full Disk Access.

## Contributing

Issues and pull requests are welcome. Before you open a pull request:

- Run `scripts/check.sh` and make sure it prints `OK`.
- Keep logic in `RolyCore` and cover anything that selects or removes files with tests. New tests use Swift Testing.
- Keep the macOS 14 target and put newer APIs behind `#available`.
- Write visible text in English and add the Vietnamese text to `Localization/Localizable.xcstrings`.
- Start each new source file with the SPDX header `// SPDX-License-Identifier: GPL-3.0-or-later`.
- Move files to the Trash. Never delete them permanently, and never without a preview and an explicit selection.

## License

Roly is licensed under [GPL-3.0-or-later](LICENSE). It uses the [Mole CLI](https://github.com/tw93/Mole) by tw93 and contributors, also under GPL-3.0-or-later. Roly is an independent project, not affiliated with or endorsed by Mole. See [NOTICE.md](NOTICE.md) for credits.
