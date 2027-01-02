# DESIGN.md

How irori looks and moves, for anyone (human or AI) changing the UI. Values live in `quickshell/Theme.qml`;
features live in the design doc. This file only says which value to use when. **(new)** = a rule that not every
panel follows yet: apply it to what you touch.

## Character

irori is a quiet strip of white (or near-black) paper hanging from the top edge. It appears when asked, shows
one thing, and leaves. One accent colour from the wallpaper. No shadows, gradients, glows or decoration.

## Colour

- Only `Theme` tokens. No hex, no `Qt.rgba` literals, no "white" / "black" (masks and full-screen dims excepted).
- `accent` means one of: selected, on, the primary action, progress. Never decoration.
  At most one accent *button* per panel. **(new)**
- `danger` only for errors, recording and actions that lose something; `warn` for allowed but not recommended.
  Exception: Sundays in the calendar.
- Text has two levels: `fg` and `fgDim`. No other alpha for text. **(new)**
- Contrast at least 4.5:1 for text and 3:1 for control edges, measured with a black window behind the light
  panel and a white window behind the dark one. Surfaces with text to read (open panels, toasts, dialogs) use
  `Theme.panelAlpha` (at least 86%); the closed islands follow the opacity setting.
- Colour never carries a state alone: add an icon, a word or a weight.

## Type

- Inter for words. Mono only for things read character by character: time, codes, paths, commands, key names.
  Percentages and counts are Inter with tabular figures. **(new)**
- Sizes only from `Theme.text*` / `Theme.icon*`. At most three text sizes in a panel, not counting badges. **(new)**
- Panel title `textXl` DemiBold; row title `textMd` (Settings: `textLg`); second line `textSm` `fgDim`. **(new)**
- Group headings: `SectionLabel`, sentence case ("My devices"), no capitals, no letter spacing. **(new)**

## Space and size

- Gaps: 2 between list rows, 6 inside a control, 8 between controls, 12 between groups. **(new)**
- Panel padding: 10 for list panels (launcher, clipboard, menus), 14 for the rest. **(new)**
- Panel / widget grid: columns of 380, rows of 100, gap 10 (`Theme.widgetW(cols)`, `Theme.widgetH(rows)`).
  Widths are 1–3 columns (380 / 770 / 1160); heights are rows (100, 210, 320, 430, 540, 650, 760, 870).
  Every panel declares its `cols × rows` in `PanelSizes.qml` (plugins: `"size": "1x4"` in plugin.json); plugins
  may also declare `minSize` / `maxSize` (built-ins `minCols` / `minRows` / `maxCols` / `maxRows`), defaulting to
  the whole grid (1–3 columns × 1–8 rows). Dashboard cards and desktop widgets can be resized within those
  limits on the same grid, saved per card / widget; the plugin's declared size is their default.
  Width and height include the panel's padding. A host (an island, a Dashboard card, later the Background
  widget layer on the same grid) gives the widget its box; the widget fills it, top-aligned, and lists scroll
inside rather than growing the panel. Exceptions: a special display opts out with `"autoSize": true` (the
  lyrics strip) and keeps its own content size instead; Dashboard is a host for the widgets it shows (its box
  follows its cards); the modal prompts (Polkit, tool confirm, share picker) keep their content vertically
  centered inside their grid box; plugin panels with `flush: true` draw edge to edge with no panel padding.
  Desktop widgets snap their top-left to this grid with halfway lines (190px columns / 55px rows), centered on
  the screen so the leftover margin splits evenly on both sides; drag the corner in edit mode to resize them.
- Row heights: 36 for one line, 48 for two. Buttons 28, the one full-width action 40. **(new)**
- Everything clickable is at least 24 x 24, even if it is drawn smaller. **(new)**
- Icons at the start of rows sit in a fixed-width slot, so every label starts at the same x. **(new)**
- Corners: `radiusXs` badges, `radiusSm` buttons and fields, `radiusMd` rows and tiles, `radiusLg` cards.
  Inner corner = outer corner minus padding.
- Don't put a card inside a card. Group with space first, then a `Divider`, then a card.

## Lists and selection (new)

- Keyboard lists (launcher, clipboard): the current row is filled with `accent`.
- Choosing one of several (output device, display mode): `subtle` fill, DemiBold label, check at the right.
- Hover and press always come from `StateLayer`, also on the selected row.

## Motion

- Motion shows where something came from or what changed. Nothing moves while idle or hidden (power).
- `motionFast` for colour and fades, `motionBase` for knobs, tiles and rows, `motionSlow` for islands and panels.
- Position and size use `Theme.moveCurve`; colour and opacity use `OutCubic`. No bounce, no stagger, no loops
  except `Spinner`. Everything must be instant with Reduced motion.

## Words

- English, sentence case, plain verbs: "Forget", "Capture", "Try again".
- Text that looks like a button is one; text that isn't, isn't styled like one.
- No token names, hex values or internal terms in panels.
- One ` · ` per line at most. Empty states say what to do next, in one line. **(new)**
- Losing something the user made (layout, saved network, history) goes through `Undo`. **(new)**

## Looks we avoid

These make a UI look generated. Don't add them without a reason written in the design doc:

- purple / blue gradients, glows, blurred blobs, glass on glass
- a tinted square behind every icon; a coloured stripe down the left side of a card
- tiny capital labels with wide letter spacing above every group
- everything in its own rounded card, all the same size
- mono type used only to look technical
- badges, hints and descriptions that repeat what the title already says
- sparkles or robot icons for AI features

## Before you finish

1. Used a shared widget from `popups/`? If none fits, extend one rather than drawing another.
2. Looked at it light and dark, over a black and a white window, empty, and with a very long name?
3. Works with mouse only and with Tab + Enter only?
4. Can you remove a line, a border or a word?
