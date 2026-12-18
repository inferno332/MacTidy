# MacTidy visual identity

Hand-drawn graphic illustration, one quirky character, and a clean native Mac UI underneath.
Learned from PostHog's principles (bold monoline, small reused palette, solid grounds, purposeful
character, understated motion), with nothing taken from its hedgehog, colours or type.

The test: hide the app name. A screenshot should still read as MacTidy because of Roly, the ink line and the
cobalt-and-marigold pair.

## 1. The character: Roly

**Who:** a pill bug (woodlouse). In nature pill bugs are decomposers: they clean up what everyone else
left behind. That is MacTidy's job. When frightened or resting, they roll into a ball. That gives the app
its loader, its sleep state and its signature shape.

Directions considered and dropped:

| Direction | Why it lost |
|---|---|
| Dust bunny with eyes | Is the junk, not the one who cleans. No limbs, no silhouette. |
| Tiny janitor robot | Cold and generic. A robot implies a machine cleaning a machine, with no warmth. |
| Dung beetle with a ball | A strong silhouette, but people find it gross. The ball idea is kept: Roly pushes the dust ball. |
| Moth | Moths eat your things, which is the opposite of the promise. |
| **Pill bug** | Unmistakable arched, banded back; rolls into a ball; a real cleaner in nature; slightly weird. |

**Anatomy (fixed):**
- The back is an arched loaf, higher at the head end, with **five plates** drawn as ink bands. Plate count
  never changes, because it is the silhouette.
- The face sits low at the front, below the first plate: two tall oval eyes with ink pupils and two short
  eyebrow strokes. No nose, no mouth except in big moments (open "o" when discovering, a grin when celebrating).
- **Two long antennae, each bending once,** ending in a round knob. The antennae are its hands: they hold
  the magnifier and point. Expression comes from the brows first and the antennae second.
- Four visible stubby legs, two small tail prongs.
- A marigold bandana knotted round the first plate. It is the cleaner's uniform and the one warm spot on a cool body.
- Never a back view. Faces right or three-quarter right, mirrored only when the composition demands it.

**States** (each maps to real app state, never decoration):

| State | Pose | Used when |
|---|---|---|
| Idle | Standing, antennae relaxed | Overview with nothing to report |
| Working | Antenna holds a magnifier up, legs shuffle | A scan or a list is loading |
| Discovering | Antennae straight up, eyes wide, mouth "o" | A scan found something; Overview has advice |
| Cleaning | Leans in and pushes the dust ball | Moving items to the Trash |
| Celebrating | Rears up, antennae in a V, grin | Items moved, space freed |
| Worried | Brows tilted in, antennae droop | An error or a critical warning |
| Resting | Rolled into a ball with antennae tucked; asleep | An empty state with nothing to do |

## 2. Illustration language

- **Line:** one ink monoline, `Ink.line` = 3.4 units in a 100-unit drawing (about 2.5 pt at the sizes
  used), round caps and joins. Inner details (plates, folds) use 0.75 of it. No hairlines, no other weights.
- **Shapes:** drawn with hand-placed Bézier curves, never rectangles or circles left geometric. Every outer
  shape has one deliberate asymmetry (a lower rear, a lopsided lid, a dented box corner).
- **Fill:** flat. One fill per shape plus at most one **hard-edged shade shape** in a darker tone of the
  same colour, always on the lower right.
- **Shadow:** a hard offset copy of the silhouette, down and right (3, 3.5 units), in ink at low
  opacity. For things standing on the ground, a flat hard ellipse that follows the body when it jumps.
- **No** gradients, blur, glow, grain, noise, halftone, or floating blobs.
- **Composition:** one subject, whitespace around it, nothing cropped. A spot illustration is one object; a
  hero is Roly plus at most one object.

## 3. Colour

| Name | Hex | Use |
|---|---|---|
| Ink | `#1D1B22` | Every outline, pupils, the hard shadow |
| Cobalt | `#4C5BD4` | Roly's body; the app accent (buttons, selection, progress) |
| Cobalt light | `#AEB7F7` | Roly's face and belly; light fills |
| Marigold | `#F6B42C` | The warm accent: Roly's bandana, highlights in art. Never body text. |
| Tomato | `#EB5A3C` | Trash and danger in art only; status colours in the UI stay system red |
| Mint | `#5FC7A2` | Success in art |
| Lint | `#CFC8DA` | Dust and junk |
| Card | `#FFF8EA` | Paper, labels, the eye whites |
| Kraft | `#D9A76A` | Boxes and wood |

The more colours a picture uses, the less each one means. A spot uses ink, card and at most two
colours from the table.

## 4. Product UI

- Native first: system fonts, `List`, `Table`, toolbars, sheets, keyboard and accessibility as they are.
- One warm neutral page in each appearance for every page (no per-page tints). Cards are a slightly lighter
  surface with a hairline edge and no shadow. Depth belongs to the art.
- Display type (page heroes and big numbers only): SF Pro Rounded, heavy. Everything else uses SF Pro.
- Accent: Cobalt. Marigold appears in the UI only as the badge on Roly's bandana colour, never on text.
- Real values never sit inside artwork. Art goes on one side and numbers on the other.

## 5. Where art appears

Restraint: at most one illustration on screen per page, and only where it explains a state.

| Place | Art |
|---|---|
| Overview hero | Roly in the state that matches the Mac's condition, with one sentence |
| Start pages (before a scan) | The module's object, drawn as a spot |
| Progress | Roly working (scans) or rolled and rolling (short waits) |
| Results with nothing found | Roly resting |
| Clean-up done | Roly celebrating next to the emptied spot |
| Errors | Roly worried |

**Module objects:** Clean Up uses the dust ball; Uninstall a taped box with an app tile poking out; Disk a
drawer stuffed too full; History a ledger; Processes a wind-up key; Startup an alarm clock; Updates a parcel
with string; Maintenance an oil can; Tools a toolbox.

## 6. Motion

- Puppet-rigged: body, antennae, brows, legs and ball are separate parts with their own timing. The ground
  shadow shrinks as Roly rises.
- Pose changes play one short reaction (a hop with squash and stretch, 0.35 s), then settle to a still frame.
- Looping only while the app is really working (scan, move). Idle and resting do not loop.
- Easing: `snappy` for UI, a short spring with no visible overshoot for the character.
- Buttons: a press that pushes down; no hover animation.
- Reduce Motion: every pose shows as its still frame, with no hop and no loop.

## 7. Quality gate (first pass)

| Question | Answer |
|---|---|
| Its own recognisable character? | Yes. Roly's five-plate arched back, bent antennae and marigold bandana read at 48 pt and as a plain outline. |
| Bold and expressive? | Yes. One 3.4-unit ink line, flat fills, one hard shade, a hard offset shadow. Feeling comes from brows and antennae. |
| Custom-designed? | The shapes are hand-placed Bézier paths, drawn for this app. The line is still perfectly even, which is the weakest point: a pass of tapered ends and small hand variation would push it further. |
| Consistent outlines and shapes? | Yes. Every picture goes through one `Pen`, so weight, shade and shadow cannot drift. |
| Distinctive palette? | Cobalt with marigold, ink and card. Tomato, mint, lint and kraft are for objects only. |
| Avoids generic AI look? | No gradients, glow, blur, grain or blobs anywhere in the art. |
| Native, polished UI? | System type, lists, toolbars and sheets are unchanged; one quiet surface replaces the per-page paper tints. |
| Restraint? | At most one illustration per page, always tied to a state. |
| Deliberate animation? | A pose change plays one hop and stops. Only real work loops: scanning about 4% CPU, idle 0%. |
| One brand? | Overview, Clean Up, start pages, progress, summary and errors share the same character and objects. |

Not yet checked in the running app: light appearance (checked on the art sheet only), Reduce Motion, the
celebrating summary after a real move to the Trash, and the worried error banner.

## 8. Scenes (2.0)

Every page that has data now stands in one shared room (`Sources/TidyArt/Stage.swift`): a wall, a
floorboard floor, the same lamp, shelves and crates. Items in a scene are drawn from real values only.
A scene shows as many items as fit its width, always the largest. The full list sits beside it.

| Page | Scene | What the data drives |
|---|---|---|
| Overview | The office | Dial = CPU, jar level = memory in use, crate stack = disk used (one crate per sixth). Lamp colour = health (mint, marigold, tomato). Roly's pose = advice. A Dustling moves in behind the crates above 85% disk. |
| Clean Up | The workshop | One lint heap per group, sized by its bytes, with Dustlings on it. A flag marks a selected group (half-raised when partly). Clicking a heap toggles the group. Roly searches while scanning, carries to the bin while moving, celebrates by a full bin when done, and sleeps when nothing was found. |
| Uninstall Apps | The departure station | The largest apps wait as parcels sized by their real size. Selected apps stand on the platform in marigold with their real size. Clicking a parcel selects that app. |
| Disk Usage | The warehouse | The six largest items: folders are crates, files are drums, height by real share. A ladder leans on the biggest. Clicking a crate opens the folder; clicking a drum selects the file. |
| Processes | The control room | The four busiest apps as machines: the dial is CPU (full = one core), the tank is memory, and the light shows idle, working or a busy core. |
| Other start pages | A corner of the room | The page's object with Roly beside it. |

**The cast.** Roly is the lead. Dustlings are the clutter a scan finds: lint lumps with eyes and thin legs,
harmless and a little smug. Parcels, crates, drums and machines are props, never characters.

**Motion.** Readings are `Animatable`, so needles, levels and containers glide to each new value
(0.7 s), and nothing moves between readings. Overview readings are rounded (CPU to 5%) so small flickers
don't redraw. A timeline runs only during real work (a scan, a move) at 20 fps. Reduce Motion
shows still frames, and the scan shows a spinner beside Stop.

**Measured.** On Overview, 20-second average CPU was 21.9% on the previous release and 27.1% for this
version before rounding the readings. Most of that is the live sensors and process list, which were
already there. With a live scene at 30 fps, Processes measured 15–18% above a still page; that is why
those scenes are now still between readings.

Not yet checked in the running app: light appearance, Reduce Motion, the moving sequence and the
done state after a real move to the Trash, the station during an uninstall, and CPU after the rounding
(the window was in the background for that sample).
