# MacTidy visual identity

Hand-drawn editorial illustration, a small odd cast, and a clean native Mac UI underneath. Learned from
the broad principles of handcrafted brand illustration (bold imperfect line, limited vivid palette, colour
blocking, selective print texture, characters with opinions), with no other brand's characters, artwork,
colours or type.

The test: hide the app name. A screenshot should still read as MacTidy because of Roly's nose and shell,
the wobbling brush line, and cobalt against cream with one warm block.

## 1. The character: Roly

**Who:** a pill bug (woodlouse). In nature pill bugs are decomposers: they clean up what everyone else
left behind. That is MacTidy's job. When frightened or resting, they roll into a ball. That gives the app
its loader, its sleep state and its signature shape.

**Anatomy (3.0, fixed):**
- A tall, lopsided shell, highest behind the middle, with **five plates** of different widths and one
  cream shine on the crown of each. Halftone dots shade its lower right.
- A small head pushed low and forward under the shell, drawn a size up from the body: big face, small
  body is the joke.
- **A coral bulb of a nose** that pokes past the head. It is the most remembered thing about him.
- Mismatched eyes set high on the head (the far one smaller), under **heavy lids**. The lids and the thick
  floating brows carry the mood: half shut when content, gone when alarmed.
- Two long antennae, each bending once. They are his hands: they hold the magnifier, the mug, the fan,
  and they prop things up.
- A fringe of seven tiny legs with round navy feet, and two splayed tail prongs.
- A mustard knitted scarf with two coral stripes, its tail flying behind.

**States** each map to real app state; the Overview adds moods of its own (section 8).

| State | Pose | Used when |
|---|---|---|
| Idle | Standing, lids a little heavy | Nothing to report |
| Working | Magnifier held out, legs shuffle | A scan or a list is loading |
| Discovering | Lids gone, brows up, mouth "o" | A scan found something |
| Cleaning | Leans in and pushes the dust ball | Moving items to the Trash |
| Celebrating | Rears up, antennae in a V, grin | Items moved, space freed |
| Worried | Brows tilted in, antennae droop, sweat | An error or a critical warning |
| Resting | Rolled into a ball, nose peeking out | An empty state with nothing to do |

## 2. Illustration language

- **Line:** a brush-pen line. Every contour goes through `Pen`, which redraws it by hand: walked in short
  steps, nudged off its plan by a slow seeded wave (`Ink.wobble`), then smoothed. A second, thinner pass
  offset towards the light's far side makes the lower-right edges heavier. A character drawn scaled keeps
  the scene's line weight (`Pen.moved(_:scale:)`).
- **Shapes:** hand-placed curves and `Path.blob`, never a geometric primitive left as it is. Each figure
  has its own silhouette: Roly is a loaf, Hal is tall and thin, Volt is squat and wide, Ottilie is long and low.
- **Shade, chosen per surface, never everywhere:** halftone dots (`Pen.halftone`) that fade away from a
  point, for shells, bins, jars and colour blocks; ruled hatching (`Pen.hatch`) for the shadow side of
  wood, paper and skin. One flat shade shape where neither fits.
- **Shadow:** a hard offset copy of the silhouette, down and right. On dark pages every figure also stands
  on a die-cut sticker edge (`Ink.cut`) so the ink line still reads against navy.
- **Composition:** one large flat colour block per scene in a designed shape (a disc, a tall panel, an arch,
  a ceiling band), cut by the frame. Figures overlap it and each other; the Overview puts Roly on a nearer
  floor line than the room behind him. Small odd details are allowed when they say something (a crooked
  portrait of Roly, a fuzz living behind a full cabinet, a plant cropped by the frame).
- **No** gradients, glow, blur, random grain, isometric or glossy 3D, or floating decoration.

## 3. Colour

| Name | Hex | Use |
|---|---|---|
| Ink | `#17182B` | Every outline, pupils, the hard shadow |
| Cobalt | `#3152DA` | Roly's shell; the app accent (buttons, selection, progress) |
| Cobalt light | `#A9B8FF` | Roly's face; cool fills |
| Navy | `#253063` | Feet, screens, signs; the dark page |
| Coral | `#F2604A` | Roly's nose, the bin, heat and danger in art |
| Tangerine | `#F7923A` | Volt, mugs, warm blocks |
| Mustard | `#EDBA36` | The scarf, selection in art, warm blocks. Never body text. |
| Mint | `#95D5B6` | Hal, calm, success in art |
| Card | `#FCF3E1` | Paper, tags, eye whites |
| Lint, kraft, steel | | Clutter, wood, metal |

Pages stay quiet so the pictures carry colour: warm cream paper in light mode, deep navy in dark.
On a dark page colour blocks use their own night tone (`StageFrame.block`), not a transparent wash.

## 4. Product UI

- Native first: system fonts, `List`, `Table`, toolbars, sheets, keyboard and accessibility as they are.
- One page colour in each appearance for every page (cream in light, navy in dark; no per-page tints). Cards are a slightly lighter
  surface with a hairline edge and no shadow. Depth belongs to the art.
- Display type (page heroes and big numbers only): SF Pro Rounded, heavy. Everything else uses SF Pro.
- Accent: Cobalt. Mustard stays in the art, never on text.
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

## 7. Quality gate (3.0)

| Question | Answer |
|---|---|
| Its own recognisable character? | Roly's lopsided shell, coral nose, heavy lids and scarf read at 48 pt. Each supporting character has a different silhouette, not a recolour. |
| Hand-drawn, not geometric? | Every contour wobbles and every outline thickens on its shadow side; no shape is drawn as a perfect rectangle or circle. |
| Selective texture? | Halftone and hatching sit on chosen surfaces only; walls, floors and labels stay flat. |
| Composition? | One designed colour block per scene, overlap, a nearer floor for Roly on the Overview, crops at the frame. |
| Driven by data? | Sizes, levels, needles, puffs and the Overview's mood come from real readings only. |
| Restraint in motion? | A state change plays one hop. Only real work loops. Reduce Motion shows still frames. |

## 8. Scenes

Every page that has data stands in one shared room (`Sources/TidyArt/Stage.swift`). Items in a scene are
drawn from real values only. A scene shows as many items as fit its width, always the largest; the full
list sits beside it.

| Page | Scene | What the data drives |
|---|---|---|
| Overview | The office | The Mac is a machine: its screen traces the CPU (taller, quicker waves as it works), its dial reads it, its chimney puffs with it. Memory is a crate stack (one crate per fifth) that tips as memory gets tight. The disk is a filing cabinet with paper sticking out as it fills. The disc behind and Roly's mood follow `OfficeMood`. |
| Clean Up | The workshop | One heap per group, sized by its bytes. Each group has its own kind of clutter: fuzz, crumpled scraps, cache crumbs. A coral flag marks a selected group (half-raised when partly). Roly searches, carries to the bin, celebrates or sleeps. |
| Uninstall Apps | The station | The largest apps wait as suitcases sized by their real size. Selected apps stand on the platform in mustard, their tags hung on its edge. Hal the heron flags them off. |
| Disk Usage | The store room | The largest items: folders are crates, files are jars, height by real share. Ottilie the snail climbs the biggest, leaving a shine. |
| Processes | The control room | The busiest apps as boilers: size is memory against the largest, the dial is CPU (full = one core), the window is memory, puffs and the light show load. The busiest wears a coral band. Volt watches from a crate and panics at a busy core. |
| Other start pages | A corner | The page's object with Roly beside it, a colour disc behind. |

**Overview moods** (`OfficeMood.resolve`, tested): no readings yet → *checking* (magnifier); heat or a busy
process → *hot* (the machine glows coral and steams, Roly fans it); memory pressure → *crowded* (Roly props
up the leaning stack); disk almost full → *stuffed* (the drawer will not shut, Roly pushes it, pages spill);
CPU at 85% or more shows *hot* even with no advice; otherwise serious → *alarmed*, advice → *curious*,
all fine → *calm* (Roly leans on the machine with a mug, lids half shut).

**The cast.**
- **Roly**, the lead.
- **Clutter**: fuzz (a hairy lint ball, one eye bigger), scraps (a crumpled page with a toothy grin), crumbs
  (a mustard chip full of holes, pleased with itself). Harmless and a little smug.
- **Hal**, the heron porter of the station: knees bent backwards, coral cap, beak like a letter opener.
- **Volt**, the frog engineer of the control room: squat, tangerine, overalls, a hard hat too small and a
  wrench too big.
- **Ottilie**, the snail archivist of the store room: eye stalks, a monocle, a coral spiral shell with three
  boxes strapped on.

**Motion.** Readings are `Animatable`, so needles, levels and containers glide to each new value (0.45 s)
and nothing moves between readings. A change of state or mood plays one hop of the cast
(`KeyframeAnimator`), then stillness. A timeline runs only during real work (scan, move, the Overview's
first check) at 20 fps. Overview readings are rounded (CPU to 10%, memory to 5%) so small flickers do not
redraw the room. Reduce Motion shows still frames with no hop.

**Measured** (this version, Overview in front, a busy machine): 30% average CPU over 30 s, down from 42%
before the rounding above. Most of it is the live sensors, tiles and process list; a still page (Tools)
was under 1%. The previous release was not measured in the same session.

Review sheet: `swift run ArtSheet <file.png> [dark] [offices]` renders every scene, every Overview mood,
every pose and object.
