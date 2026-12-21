# Roly visual identity (5.0 — Editorial Ledger)

16-bit pixel diorama behind hand-torn archival paper with 1-bit Bayer dithering, paired with a quiet native
macOS SwiftUI interface. Character craft borrows from the broad principles of deadpan editorial mascots
(warm espresso outlines, muted two-tone flat fills, understated expression, chunky silhouettes) and
hand-torn print collages — with no other brand's characters, artwork, colours or type.

The test: hide the app name. A screenshot should still read as Roly because of Roly's bulb nose and
ordered-dithered cobalt shell, the hand-torn fibrous paper edge revealing the workshop, and the quiet
Field-Notes dot-grid surface underneath native SF Pro controls.

## 1. The character: Roly

**Who:** a pill bug (woodlouse). In nature pill bugs are decomposers: they clean up what everyone else
left behind. That is Roly's job. When frightened or resting, they roll into a ball. That gives the app
its loader, its sleep state and its signature shape.

**Anatomy (fixed):**
- A tall, lopsided segmented shell with **five plates** in muted cobalt blue, shaded with ordered
  checkerboard pixel dithering. Zero glossy shine.
- A big low cream head pushed forward under the shell: big face, small body.
- **A muted terracotta-coral bulb nose** that pokes past the head. It is the most remembered feature.
- Mismatched eyes under **heavy lids** and thick floating brows. The lids, brows and antennae carry the
  mood (deadpan, never screaming cartoon panic).
- Two bent antennae expressing mood.
- A fringe of tiny legs with rounded navy nub feet. **Front legs emerge cleanly under the scarf/belly**
  and hold the props (magnifier, mug, fan). Never attached to the cheek, never human fingers.
- A mustard-and-rust knitted striped scarf with a short trailing tail.

**States** each map to real app state; the Overview adds moods of its own (section 7).

| State | Pose | Used when |
|---|---|---|
| Idle | Standing low, lids half shut | Nothing to report |
| Working | Holds brass magnifier out under scarf | A scan or list is loading |
| Discovering | Lids up, brows up, tiny "o" mouth, antennae up | A scan found something |
| Cleaning | Leans in and pushes a grey dust ball | Moving items to the Trash |
| Celebrating | Rears up a little, antennae in a V, grin | Items moved, space freed |
| Worried | Brows tilted in, antennae droop, tiny sweat drop | An error or critical warning |
| Resting | Rolled into a cobalt ball, nose and scarf peeking out | Empty state with nothing to do |
| Rolling | Resting sprite rotated in 90° steps (4 fps) | Short wait loader |

## 2. Visual direction (4.0)

- **Hero metaphor ("under the hood"):** ~38–40% of the Overview hero is quiet archival paper for native
  typography and buttons (with a subtle 1-bit Field-Notes dot grid and a small per-mood paper mark near
  the bottom corner). A raw, white fibrous **hand-torn paper edge** with one compact curled tongue peels
  open to reveal a sunlit (or night-lit in Dark Mode) 3/4 16-bit workshop stage.
- **Dither & shading:** 1-bit ordered Bayer dithering on the paper fold/shadow and ordered checkerboard
  pixel dither on Roly's shell and workshop surfaces. No smooth gradients, glow, blur or glossy 3D.
- **Dark mode:** Deep charcoal-navy archival paper (`#1C242C` / `#242434`), pale slate fibrous rip edge,
  starry night window, and a hanging enamel lamp casting a warm golden-amber dithered light cone. Dark
  Roly sprites gain a 1-px slate outer rim (`#59627E`) so the espresso outline reads cleanly on dark surfaces.
- **Spot objects:** Each of the 9 module objects sits on its own irregular hand-torn cream paper scrap
  with a coarse Bayer drop shadow and a cached 1-native-px `#CFC6B4` offset mask to separate from light UI.

## 3. Locked 21-colour sprite palette

| Name | Hex | Use |
|---|---|---|
| Ink | `#2A1E1A` | Outlines, pupils, brows |
| Cream | `#EDE6D8` | Background key (transparent after slicing), paper |
| Cream light | `#F7F1E4` | Roly's head/belly, torn scrap highlight |
| Paper shadow | `#CFC6B4` | Ground shadow, spot scrap offset mask |
| Cobalt deep | `#2E447E` | Deepest shell dither |
| Cobalt dark | `#3F5DA8` | Shell shadow |
| Cobalt mid | `#6F8DCC` | Roly's shell base |
| Cobalt light | `#A9BCE4` | Shell highlight dither |
| Nose | `#D0654E` | Bulb nose, oil can |
| Mustard | `#D8A43E` | Scarf stripe |
| Rust | `#A9503A` | Scarf stripe, clock body |
| Navy feet | `#26304F` | Rounded nub feet |
| Wood dark | `#7C4A2A` | Crates, deep wood shadow |
| Wood mid | `#A86A3C` | Crates, cardboard |
| Wood light | `#C99260` | Crates, kraft highlights |
| Grey dark | `#7D8087` | Dust ball shadow |
| Grey light | `#B4B6B8` | Dust ball body |
| Steel | `#5E6670` | Drawer, toolbox |
| Mint | `#94C4AE` | Calm accent |
| Brass | `#C9A24A` | Wind-up key, magnifier, bells |
| Green ledger | `#5F7F5A` | History ledger |

Full Overview scenes use `--free` step-8 quantization so atmospheric lighting and wall palettes stay rich
(calm mint `#94C4AE` / night `#3E6B5C`, crowded cobalt / night `#2E4168`, hot coral `#D6735F` / night
`#7A3B32`, stuffed mustard `#D8B059` / night `#6E5A2A`).

## 4. Asset list & pipeline

Assets live in `Sources/RolyArt/Pixel/` (bundled via SwiftPM `resources: [.copy("Pixel")]` and copied
into `Roly.app/Contents/Resources/Roly_RolyArt.bundle`):

- **Roly (14 PNGs):** `roly-{idle,working,discovering,cleaning,celebrating,worried,resting}.png` and
  matching `-dark.png` variants (1-px `#59627E` outline).
- **Module spots (9 PNGs):** `spot-{dustBall,box,drawer,ledger,windUpKey,alarmClock,parcel,oilCan,toolbox}.png`
  (raw values of `ArtObject`).
- **Overview offices (8 PNGs, `447×251` native):** `office-{calm,crowded,hot,stuffed}-{light,dark}.png`.

Pipeline scripts in `scripts/pixel-art/`:
1. `snap.swift`: snap each source pixel to its nearest colour (locked 21-colour palette for sprites, or
   step-8 `--free` mode for scenes), search optimal grid phase `(ox, oy)`, mode-vote each `N×N` block with
   ink priority (`≥ 25%`), and upscale nearest-neighbour. Chosen factor: **`N = 3`** for all assets
   (preserves eyes, lids, magnifier ring and steam better than `N = 4`).
2. `slice.swift`: projection-based row/column segmenter with closest-gap merging, exact `#EDE6D8`
   background removal, 1-pass non-ink `--despeckle`, and optional `--dark-outline 59627E`. Also provides
   `measure-tear` to measure paper fill hex and `tearX`.

## 5. Rendering & integer scaling rules

- **Sprites (`PixelSprite`):** draw at the largest integer pixel scale `k = floor(min(Wpx/w, Hpx/h))`
  that fits the proposed box using `.interpolation(.none)`. Only when `k < 1` (compact slots such as
  `ErrorBanner`) fall back to `.interpolation(.high)` fit scaling.
- **Overview hero (`PixelOffice`):** full-bleed non-integer `.interpolation(.none)` crop anchored to keep
  the floor, Roly and top props visible (`y0 = -(drawH - H) * 0.88`), with the tear kept right of
  `reserve` (`420 pt`), and `paperOverride` seamlessly feathering the PNG's left paper margin into
  the active Editorial Ledger surface (`#E8E1D3` light / `#191816` dark).
- **Safe fallback:** `PixelArt` locates `Roly_RolyArt.bundle` without `Bundle.module` (so a missing
  bundle never traps). Any missing asset gracefully falls back to the legacy procedural `Canvas` art.
- Real numbers never sit inside artwork.

## 6. Product UI (Editorial Ledger)

- **Flat print palette (zero blue SaaS cast, zero drop shadows or glow):**
  - Light: newsprint `#E8E1D3`, tab rail `#DDD5C4`, elevated sheet `#ECE6DA`, ink `#1B1815`, muted `#5C554B`.
  - Dark: matte charcoal `#191816`, tab rail `#121110`, elevated sheet `#201E1B`, ink `#EDE7DA`, muted `#9E9689`.
  - Spot accents: terracotta (`#B8422C` light / `#D0654E` dark) for warnings, stamps and `Color.brand`; sage (`#2F6E52` light / `#78B899` dark) for healthy status.
- **Navigation:** edge-to-edge flat folder-tab rail (`WorkshopTopNav`) in `RootView` with `0 pt` tabs,
  `1 pt` ink dividers, active tab melting straight into the page paper, and an inverted live telemetry
  stamp (`RAM xx% · xxx GB FREE`) on the right. Native macOS toolbars and `⌘1`–`⌘0` shortcuts stay intact.
- **Overview:** full-bleed torn-paper hero → 5-column horizontal ruled ledger strip (`CPU | GPU | MEMORY | DISK | FAN`) → open 2-column broadsheet (`HEAVIEST APPS` | `WORKSHOP LEDGER`).
- **Functional pages (`Clean Up`, `Uninstall Apps`, `Disk Usage`, `Processes`, `Startup Items`, `Updates`, `Maintenance`, `Tools`, `History`):** constrained centered reading columns (`maxWidth: 980` for lists, 2-column flat layout on `Tools`), `LedgerSectionHeader` uppercase monospace kickers with `1.5 pt` ink rules, `LedgerOutlineButtonStyle` (`0 pt` flat ink buttons), and sharp `LedgerActionButtonStyle` primary buttons.
- **Menu Bar HUD:** synced to the same flat Editorial Ledger palette, `0 pt` `CHECK`/`HEALTHY` stamp, inverted ink `Open Roly` action, and crisp `FillBar` meters.

## 7. Mood → scene mapping

| `OfficeMood` | Scene asset |
|---|---|
| `calm`, `checking`, `curious` | `office-calm-{light,dark}` |
| `crowded` | `office-crowded-{light,dark}` |
| `hot` | `office-hot-{light,dark}` |
| `stuffed`, `alarmed` | `office-stuffed-{light,dark}` |

Mood transitions cross-fade (`0.35 s` ease-in-out; instant with Reduce Motion).

## 8. Motion

- **One-shot reaction:** changing `RolyPose` plays one short hop (`0.6×` legacy keyframe heights) and
  settles to a still frame.
- **Stepped loops (real work only):** `working` and `cleaning` use `TimelineView(.periodic(by: 1/6))`
  (6 fps) for a 1-native-px bob (`y` for working, `x` for cleaning). `rolling` rotates the resting ball
  in 90° steps at 4 fps.
- **Idle and resting** do not loop.
- **Reduce Motion** (or `animates: false`): every pose and mood renders as a still frame with no hop,
  no loop and no cross-fade.

## 9. Layered 16-bit interactive dioramas (`PixelDiorama` / `DioramaScenes`)

All five data-driven scenes render as **full-bleed, zero-card layered 16-bit pixel dioramas** (`Sources/RolyArt/PixelDiorama.swift` + `DioramaScenes.swift`) combining empty `N=3` room backdrops (`room-{office,workshop,station,warehouse,control}-{light,dark}.png`) with real `N=3` 21-colour cast & prop sprites (`cast-*`, `critter-*`, `prop-*`, including `#59627E` dark-rimmed variants):

- **Overview (`InteractiveOfficeScene`):** empty torn-paper workshop floor populated live with the Mac machine (CPU steam puffs), `1–5` stacked leaning RAM crates, closed/overflowing Disk filing cabinet, and Roly dynamically stationed at the strained component. Hover reveals live telemetry; click jumps directly to `Processes` or `Disk Usage`.
- **Clean Up (`InteractiveWorkshopScene`):** sunlit/night-lit workshop with red trash bin, Roly, and 3 clutter critters (`fuzz`, `scrap`, `crumb`) crowning real byte-scaled category heaps; clicking any pile toggles selecting that whole category and plants a terracotta flag.
- **Uninstall Apps (`InteractiveStationScene`):** vintage departure station with **Hal** the heron porter at the raised departure platform and Roly inspecting real byte-scaled suitcases; click selects an app, `⌘`-click toggles batch uninstall and moves suitcases onto the platform while Hal waves his departure flag.
- **Disk Usage (`InteractiveWarehouseScene`):** archive warehouse with **Ottilie** the archivist snail and Roly tending wooden crates (folders) and glass canisters (files) sized by real bytes; clicking a crate drills into that folder, clicking a canister selects it for Trash.
- **Processes (`InteractiveControlRoomScene`):** steam boiler control room with **Volt** the frog engineer and Roly watching the 4 busiest live apps as riveted copper/slate boilers with live CPU pressure needles, memory firebox bars, and stepped pixel steam puffs; clicking any boiler filters the process list below.

Idle states cost `0 fps`; stepped work loops run strictly at `3.5–5 fps` only during active scans, moves, or high CPU load, and halt completely under Reduce Motion. The 9 transparent floating module icons live in `Sources/RolyArt/Pixel/icon-*.png`.
