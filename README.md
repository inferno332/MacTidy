<p align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Roly icon">
</p>

<h1 align="center">Roly</h1>

<p align="center">
  A native macOS app that cleans up and monitors your Mac, built with SwiftUI on top of the Mole CLI.
</p>

<p align="center">
  <a href="https://github.com/inferno332/Roly/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/inferno332/Roly?label=release&color=22201D"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="License: GPL-3.0-or-later" src="https://img.shields.io/badge/license-GPL--3.0--or--later-blue">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/overview-dark.jpg">
    <img src="docs/screenshots/overview.jpg" width="860" alt="The Overview page with live CPU, GPU, memory, disk and fan readings beside a paper map of the apps that use the most memory">
  </picture>
</p>

<table>
  <tr>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/clean-up-dark.jpg">
        <img src="docs/screenshots/clean-up.jpg" alt="The Clean Up page during a scan, with the sizes found so far on Roly's cutting mat">
      </picture>
    </td>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/uninstall-apps-dark.jpg">
        <img src="docs/screenshots/uninstall-apps.jpg" alt="The Uninstall Apps page with quick picks beside Roly's parcel cutting mat">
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
        <img src="docs/screenshots/disk-usage.jpg" alt="The Disk Usage page with quick-scan locations beside the 7-layer sculpted torn-paper cenote well">
      </picture>
    </td>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/processes-dark.jpg">
        <img src="docs/screenshots/processes.jpg" alt="The Processes page with a table of apps beside a paper map of the same apps">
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
        <img src="docs/screenshots/updates.jpg" alt="The Updates sub-tab under Apps listing available App Store, Sparkle, and Homebrew updates">
      </picture>
    </td>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/startup-items-dark.jpg">
        <img src="docs/screenshots/startup-items.jpg" alt="The Startup Items sub-tab under System listing login items and background services">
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
        <img src="docs/screenshots/maintenance.jpg" alt="The Maintenance sub-tab under System with quick repairs beside Roly's instrument bench">
      </picture>
    </td>
    <td>
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/tools-dark.jpg">
        <img src="docs/screenshots/tools.jpg" alt="The Tools sub-tab under System with network speed test and local utilities beside Roly's workbench">
      </picture>
    </td>
  </tr>
  <tr>
    <td align="center">Maintenance</td>
    <td align="center">Tools</td>
  </tr>
</table>

Roly never deletes anything permanently. Files go to the Trash only after you preview, select and confirm them, and the History page can put them back. The window sits on one continuous 300gsm cold-press cotton sheet (or matte charcoal rag in Dark Mode) with artwork that shows real data: torn-paper maps sized by memory, CPU or disk use on Overview, Processes and Disk, and hand-painted scenes elsewhere. Dense lists and tables open to a wide workspace with a slim torn-paper margin and a one-click toggle. `View > Hide Artwork` leaves the whole window to the content.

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
| Overview | Shows what needs attention alongside a 5-metric live strip (CPU, GPU, memory, disk, fan), forgotten background helper detection, the heaviest apps, and live network and battery readings. A paper map beside them shows memory, CPU or disk use; click a reading to change it, or a piece to see that app. Includes a companion menu bar panel with a 3-ply torn corner peel, quick controls, and an optional alert when the disk is almost full. |
| Clean Up | Finds caches, logs, build folders, installers, duplicate files, large files you have not used in a long time, data left by removed apps, and old Claude Code, Codex and Cursor sessions. Nothing is selected for you, and the total keeps what is safe to clean now apart from what open apps are using and what needs a look first. You can search, sort, list every file in a row and preview before selecting, toggle parcel tags on Roly's cutting mat, and keep an always-skip list. |
| Uninstall Apps (`Apps`) | Removes one or more apps with their data, or only the data. Shows quick picks for apps unused in 6+ months, expands to a wide file-path checklist when inspecting leftovers, skips running apps, finds apps outside Applications folders, and lists Homebrew command line tools with the command that removes them. |
| Updates (`Apps`) | Grouped inside the `Apps` tab (`⌘4`). Covers Homebrew (one at a time or all), the App Store and apps that use Sparkle. You can skip updates and read release notes when the source has a release page. |
| Disk Usage | Torn-paper map with a piece for each folder, its share and animated steps into subfolders, list view, Quick Look with the space bar, and large files grouped by kind and last use. Swipe with two fingers to go back and forward. |
| Processes | Lists your own processes (grouped by app or flat) with memory, CPU and power use, `:port` lookup, and forgotten helper warnings. A live paper map beside the list has a piece for each of the heaviest apps, in the same colour as its row. You can search, quit or force quit them. |
| Startup Items (`System`) | Grouped under `System` (`⌘7`). Turns your background tasks on or off, removes broken items and notifies you about new ones. Also shows the background items built into apps. |
| Maintenance (`System`) | Grouped under `System` (`⌘8`). Resets Quick Look, DNS, the "Open With" menu, AirDrop, the clipboard, the keyboard menu, Finder, the Dock and checks Spotlight, Touch ID `sudo`, and `.DS_Store` defaults. |
| Tools (`System`) | Grouped under `System` (`⌘9`). Keeps the Mac awake, cleans the screen, hides desktop icons, ejects external disks, tests network speed and shows which apps use the network. |
| History | Restores a whole group or single items (`⌘0`) that were moved to the Trash, even if Roly quit partway through. |

## Install

### Requirements

- macOS 14 Sonoma or later. The downloads are for Apple silicon; on an Intel Mac, [build from source](#build-from-source).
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
   shasum -a 256 -c Roly-0.6.0.sha256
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
   gh release create v0.6.0 dist/Roly-0.6.0.dmg dist/Roly-0.6.0.zip dist/Roly-0.6.0.sha256 --title "Roly 0.6.0" --generate-notes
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
