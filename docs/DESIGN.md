# MacTidy design

> Superseded by [identity.md](identity.md): the garden was replaced by Roly and the hand-drawn library in `Sources/TidyArt`.

## Feeling

Calm and cared for: a tidy garden, not a dashboard. Motion, words and colour all serve that.

## Why it reads as generic today

The app already has a voice: cut-paper garden scenes, a paper tint per page, one `paper` curve, Core Animation for what moves. The generic part is everything below the garden.

1. **Two apps in one window.** The scene band is handmade paper; under a plain `Divider` the page is stock `List`, `ContentUnavailableView` and 5% grey cards. Nothing carries the paper down.
2. **Flat type.** Headers, cards and rows share one weight and size ladder. Only `Figure` stands out, so pages lack a clear first thing to read.
3. **Depth stops at the band.** Garden pieces have ink edges and offset shadows; content cards have no edge and no shadow, so they sit at the same depth as the page.
4. **Uneven density.** Clean Up is a full-bleed scene with hundreds of leaves; Updates and Processes are bare lists. Pages don't feel like one family.
5. **Motion has no system.** Page switches are instant. Scans swap a stock spinner for results with no transition. Removed rows vanish. Curves are ad hoc: a timing curve for hover, a bouncy spring in `GardenField`, `.snappy` elsewhere.

## Chosen direction

Paper atelier (A), with two borrowings from references:

- From Beboldr Studios: a torn paper edge where each garden band meets its page (`TornEdge`), condensed hero numbers (`Figure`, SF Pro condensed), and a short page arrival instead of long page turns.
- From booleanSequence: one colour per page for its own marks (`pageTint`, the page's garden tile colour), and a flip from false to true for work in progress (`FlipGrid`) and a single bounce for success.

Content sits on sheets of the page's paper (`paperSheet()`): one tone lighter, a thin warm edge, the garden's flat offset shadow. Lists stay native.

## Directions considered

### A. Paper atelier (recommended)

The content becomes paper too. Cards are sheets of the page's paper, one tone lighter, with a hairline ink edge and the garden's flat offset shadow. The band meets the page with a waving cut edge instead of a `Divider`. Page titles and hero numbers use the system serif (`.fontDesign(.serif)`) for character; everything else stays SF Pro. Lists stay native `List`/`Table` so keyboard, selection and density are untouched.

- Hierarchy: serif hero figure, then secondary message, then content sheets.
- Depth: three planes only: page, sheet, lifted sheet (hover).
- Risk: low. Reuses `SceneArt.flat`, `Zen.Palette` and `hoverLift`.

### B. Quiet instrument

The garden steps back. The band shrinks to a 64 pt strip on dense pages (Processes, Updates, Startup) and stays full only on Clean Up and Overview. Content follows Activity Monitor: hairline-grouped sections, monospaced digits, accent only for state. Depth comes from system materials alone.

- Hierarchy: dense, numbers first, labels second.
- Risk: low, but it gives up most of what makes MacTidy itself.

### C. Diorama

The garden becomes the stage. Each page's scene fills the window behind a single floating paper sheet that holds the content, like a pop-up book page. The scene reacts to state: leaves gather after a scan and are swept after a clean. Large rounded hero numbers.

- Hierarchy: scene first, one sheet, one action.
- Risk: high. Dense pages lose width and scroll inside a sheet; more drawing per page.

## Motion plan

Motion only where it explains a change of state, answers an action, or shows where something went.

| Moment | Motion | Why |
| --- | --- | --- |
| Hover on cards, tiles, sprites | Lift 3 pt, deeper shadow (`Motion.lift`) | Says it is clickable |
| Press on tiles and card buttons | Scale 0.98, no bounce (`Motion.press`) | Same-frame feedback |
| Page switch | Content fades in and rises 6 pt; band crossfades (`Motion.page`) | Continuity without sliding the whole window |
| Scan start → progress → results | Crossfade; results rise in once (`Motion.settle`) | One clear state change, no layout jump |
| Rows removed (clean, uninstall, update) | Rows collapse, total rolls down (`Motion.settle`, numeric text) | Shows what left and what it freed |
| Expand / collapse groups | Chevron turns, children open with `Motion.settle` | Spatial: children come from the header |
| Success after cleaning | Checkmark symbol bounce, freed bytes roll | One moment of reward |
| Empty states | Fade in only | Calm |

Not animated: sidebar selection (system), toolbar, sorting tables, live metric bars (values already roll), anything during typing.

### Tokens (`Shared/Motion.swift`)

- `Motion.press`: snappy, 0.15 s, no bounce. `PressableStyle` on tiles, cards and leaf piles.
- `Motion.lift`: spring 0.3 s, bounce 0.1. Hover lift, sprites, piles.
- `Motion.settle`: spring 0.4 s, no bounce. Expand, rows leaving, results arriving, rolling numbers.
- `Motion.page`: spring 0.35 s, no bounce. New page fades in and rises 6 pt; the old one fades in 0.1 s.
- `Motion.flip`: spring 0.45 s, bounce 0.15. Tiles of `FlipGrid`.
- `Motion.rustle`: spring 0.35 s, bounce 0.4. Only leaves stirred by the pointer.
- Reduce Motion: `.motion(_:value:)`, `withMotion` and the transitions turn into a 0.15 s fade; views that move things keep them still. `FlipGrid` becomes the system spinner.
