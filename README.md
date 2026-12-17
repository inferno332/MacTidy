# MacTidy (working title)

A macOS app written in SwiftUI that cleans up and monitors your Mac. It uses the Mole CLI to find files that can be cleaned.

## Features

- **Overview**: what needs attention, per-core CPU, GPU, memory, disk, battery, network, temperature, fans, and the five apps that use the most. Click Memory, Battery or Free for details. Includes a quick panel in the menu bar and an optional notification when the disk is almost full.
- **Clean Up**: caches, logs, build folders, installers, duplicate files, large files not used for a long time, data from removed apps, and old Claude Code, Codex and Cursor sessions. Search, sort and preview files before selecting them. Includes an always-skip list.
- **Uninstall Apps**: remove one or more apps with their data (running apps are skipped), or only the data. Filter apps not opened for 6 months, and find apps kept outside the Applications folders. Lists Homebrew command line tools with the command to remove them.
- **Processes**: view, search, quit or force quit your own processes, with memory, CPU and power use.
- **Startup Items**: turn the user's background tasks on or off, remove broken items, and get notified about new ones. Shows the background items built into apps.
- **Updates**: Homebrew (one at a time or all), App Store, and apps that use Sparkle. Skip updates you don't need, and see what's new when the update source has a release page.
- **Tools**: keep the Mac awake, clean the screen, hide desktop icons, eject external disks, test network speed, and see which apps use the network.
- **Disk Usage**: treemap and list, with file preview using the space bar. Groups large files by kind and last use. Swipe with two fingers to go back and forward.
- **Maintenance**: Quick Look, DNS, the "Open With" menu, AirDrop, clipboard, keyboard menu, Finder, Dock and a few more.
- **History**: restore a whole group or single items that were moved to the Trash, even if the app was closed partway through.

MacTidy never deletes permanently. Files only go to the Trash after you select and confirm them, so disk space is freed only when you empty the Trash.

## Limitations

- Apps owned by root may not be removable. System services are view only.
- Uninstalling an app installed with Homebrew does not remove Homebrew's record of it.
- There are no controls for fans, charge limit or external display brightness, because macOS has no public API for them.
- Data from removed apps is matched by developer name. Review it before selecting.
- Some caches need Full Disk Access.

## Languages

English is the primary language; Vietnamese is available as a translation. The app follows the macOS language and falls back to English for languages it does not support. To change it for MacTidy only: System Settings > General > Language & Region > Applications.

Text in the code is in English. Translations are in `Localization/Localizable.xcstrings`.

## Build

Requires macOS 14 or later, Xcode with Swift 6, and the Mole CLI (`brew install mole`). Without Mole, only the cache and build folder search, the disk usage page and battery health do not work.

    scripts/check.sh
    scripts/build-app.sh
    open dist/MacTidy.app

Licensed under GPL-3.0-or-later. For credits, see [NOTICE.md](NOTICE.md).
