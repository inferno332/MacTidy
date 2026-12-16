# MacTidy compared with Mole 1.25.0

Updated 2026-12-16. 123 of 127 items are done. Some of those are only partly done: DK-5 (no swipe yet), CL-15 (first steps only), TL-10 (partitions on the same drive are not grouped yet), NT-3 (app names only for the microphone, from macOS 14.2), DK-12 (large files are grouped by kind, not yet by date).
UN-13 is on hold: there is no reliable way yet to tell a deleted app from one on an unplugged drive.
Most findings about Mole come from the app's text and release notes. Not all of them were checked on screen.

## Remaining

| Item | Value | Description |
|---|---|---|
| UN-13 | med | Apps outside the two Applications folders |
| UN-14 | low | Command line tools |
| PR-8 | low | Energy column |
| ST-9 | low | Login items and embedded background items |

## Done

- OV-1: Swap alone turns the verdict to "Take a look"
- OV-2: Every accessory is drawn as headphones
- OV-3: Per-process CPU is not a live value
- OV-4: Disk warning ignores the absolute amount left
- OV-5: CPU, GPU, Network and Fan/Temperature tiles have no details
- OV-10: Disk popover lists only the startup disk
- OV-11: Battery details miss temperature, voltage and condition
- CL-1: A duplicate is moved without checking that the kept copy still exists
- CL-2: "Always Skip This Item" saves today's files, not the folder
- CL-3: Installer files of any age are offered
- CL-4: Known sections land in "Other, check the path"
- CL-5: No warning when the app that owns a cache is open
- CL-6: No way to undo "Always Skip" where it was pressed
- CL-7: No message when Full Disk Access limits the scan
- CL-8: Selection presets
- CL-11: Failures are a flat list
- CL-12: No warning for cloud-synced files
- UN-1: Apple apps show "No other data found"
- UN-2: Refresh keeps old sizes
- UN-11: Root-owned apps fail with a raw error
- UN-3: "Last use unknown" for many apps
- UN-7: An open app must be quit by hand first
- UN-8: No warning about sensitive or shared data
- UN-4: Sorting
- UN-5: No total size, no source, no data size per row
- UN-6: Filters
- DK-1: The map leaves out items without saying so
- DK-3: Trash is offered for items that will be refused
- DK-2: Large files are already delivered and thrown away
- DK-4: Only one item at a time
- DK-6: Starting points
- DK-7: Percentages and item details
- DK-9: Nothing explains unreadable folders
- PR-1: A quit that does not work looks like success
- PR-3: "Why Is This Running?" is thin
- ST-1: Items with `Disabled` in their file can never be shown as on
- ST-2: System services always show as on
- ST-4: Programs on an unplugged drive count as missing
- ST-3: No running state or error
- ST-6: No search or filters
- ST-7: Security software can be switched off
- UP-1: Offline, it says "Everything is up to date"
- UP-2: "Skip This Update" skips every future update
- UP-3: A single Update starts without any question
- UP-4: App Store checks can offer versions that cannot be installed
- UP-5: No progress or final state
- UP-6: Homebrew errors are raw
- UP-7: No last-checked time and no automatic check
- MT-1: Restart Finder and similar run without a question
- MT-2: A service that is not running is reported as failure
- MT-3: DNS refresh is half done
- TL-1: Clean Screen ends on any touch of Esc
- TL-3: Clean Screen ignores display changes
- TL-4: Keep Awake: remaining time, lengths, notice
- TL-5: Keep Awake on battery
- TL-6: Keep Awake mode
- HS-1: No overview, search or export
- HS-2: Restore gives no success message and shows one reason
- MB-1: A failed eject is invisible in the panel
- MB-2: The process list in the panel is frozen
- MB-4: What the menu bar can show
- SE-1: Full Disk Access has no status
- SE-2: Global shortcuts
- NT-1: Clicking the disk notification does not lead to Clean Up
- NT-2: The disk notification repeats every day
- KB-3: Esc and Return
- OB-1: First start
- OB-2: Pages that need `mo` fail only after a long scan
- OV-7: Grouped processes cannot be expanded in place
- OV-8: Column sorting: no direction, no name or PID, no units
- CL-9: Large data that should be managed elsewhere is not shown
- CL-10: No space forecast and no lifetime total
- CL-13: Copy the review list
- CL-15: AI tool data covers only old chats of two tools
- CL-16: Some AI and cache ages are fixed
- UN-9: Leftover rows have no kind or actions
- UN-10: Files in /Library are not mentioned
- UN-12: Homebrew record stays after uninstall
- SE-5: Always Skip list
- MB-3: Left and right click
- MB-5: Keep Awake and activity are not visible in the menu bar
- MB-6: The panel is a dead end
- MB-7: Health advice and swap missing in the panel
- SE-3: Dock icon and closing the window
- SE-4: Open at login opens the window
- KB-1: Menu bar commands
- KB-2: Find
- OV-6: Verdict misses most causes
- PR-2: Two pages with the same job, different rules
- PR-4: Ports
- PR-5: Protected processes give one reason for all
- PR-6: Search
- PR-7: Idle helpers when memory is tight
- TL-9: Network use per app
- DK-5: No forward, no up, and folders lose their place
- DK-8: Growth
- DK-11: After a move everything is scanned again
- TL-8: Speed test: cancel, loaded latency, last result
- MT-4: No "check first" and no overview of the result
- MT-5: Tasks that need no admin and are missing
- ST-5: One row per file instead of per app
- ST-8: What an item is and how it starts
- UP-8: Coverage
- OV-9: Accessories are hidden on a Mac without a battery and go stale
- TL-2: Clean Screen duration and special keys
- TL-7: Desktop icons restart Finder every time
- OB-3: Two file operations can overlap
- UN-15: Leftovers after dragging an app to the Trash
- UN-16: App names
- NT-3: Camera and microphone alerts
- MB-8: Camera and microphone in use
- DK-10: Cleanable folders, packages and tool data
- OV-12: Chart time span is not stated; no peaks
- OV-13: Uptime wording
- OB-4: Sidebar says nothing about results
- UN-17: Row and header actions
- TL-10: External drives
- CL-14: Progress is one sentence per phase
- DK-12: Group by kind, date and size
- MT-6: Memory and disk diagnosis
- SE-6: Language and temperature unit
- NT-4: Low accessory battery
- NT-5: Finished tasks
