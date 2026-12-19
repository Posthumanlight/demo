# Combat UI

**Status:** In progress (M15). §1 and §2 are implemented; the turn feed, the pointer tooltip and the debug toggle
are being built. Behaviour is covered by tests in `godot_files/tests/client/battle/highlights/` and
`godot_files/tests/client/battle/test_highlight_view.gd`.

The combat UI shows the player what they can do on the battle board and what is about to happen: where a unit
can go, what it can hit, which unit acts. It is presentation only: it never changes game state and plays no part
in the simulation, replays or the server. Everything works by touch; the mouse is a desktop convenience.

---

## 1. Board layers

The battle board is drawn as three independent layers, bottom to top. Each can be restyled without touching the
others.

| Layer | What it shows | Notes |
|-------|---------------|-------|
| **Ground** | The terrain colour of every cell, and the apron around the board | One continuous plane at ground level (§1.3). Flat terrain (open, rough, water) is only colour on it: no tiles, so no gaps. |
| **Obstacles** | Raised terrain as blocks: walls, forest (raised terrain only; flat terrain is the ground) | Height is visual only (line of sight is a rule of the terrain, not of the block). Forest is passable, so its blocks are **see-through**: highlights and units under a forest stay visible, tinted by the forest. Walls are opaque and simply cover what lies under them. |
| **Overlay** | The grid, the board edge and every highlight | One flat surface just above the ground, covering the board. |

### 1.1 The overlay

- **Grid:** a thin dark line around every cell, faint enough not to compete with the highlights. As the camera
  zooms out and cells get small on screen, the grid fades away, so a zoomed-out board never turns into noise.
- **Board edge:** a stronger light line along the outer side of the border cells marks where the playable area
  ends.
- **Highlights** sit between the two: the grid is under them, the board edge on top.
- The overlay is one surface and one draw call, whatever is highlighted (the Android budget).

### 1.2 How highlights reach the screen

The client keeps a small picture with **one pixel per cell** (the *data texture*). Each pixel says which highlight
layers cover that cell and, for unit outlines, which unit the cell belongs to:

| Channel | Meaning |
|---------|---------|
| R | Layers 0–7 (one bit each, bit = the layer's place in the draw order) |
| G | Layers 8–15 |
| B | Footprint key: which unit outline this cell belongs to (0 = none) |
| A | Reserved (0) |

The overlay shader reads a cell and its four neighbours from it and draws each layer's fill, pattern and outline.
So there are at most **16 layers**, and the picture is never bigger than the board. Changes made during a frame
are sent to the graphics card once, at the end of the frame.

### 1.3 The ground and the apron

The ground is one lit plane at y = 0 that receives shadows and casts none (`GroundView`, drawn by
`ground.gdshader`). It covers the board plus an **apron**: `GroundStyle.apron_cells` cells of ground beyond every
board edge (`BoardCoords.ground_rect`). The apron is **seamless**: outside the board the ground is the palette
colour of `GroundStyle.apron_terrain` (default open), the same as the board's base ground. Only the overlay's grid
and board-edge line mark the playable area.

`apron_cells` is **48** (`ground_style.tres`). It is set by the camera: fully zoomed out with the focus at a corner
of the camera bounds, every viewport corner ray must still hit the ground inside the apron, for the largest map
size class, in landscape, ultra-wide and portrait, at any yaw (`test_apron_covers_the_view_at_max_zoom`). The
ultra-wide view needs about 46 cells; 40 and 44 fail. It is still one quad and one draw call.

**Shader contract** (a retexture keeps these uniforms, so the ground can change without touching the board code):

| Uniform | Meaning |
|---------|---------|
| `sampler2D terrain_map` (nearest) | One pixel per board cell: the terrain's palette colour (`TerrainMap.build_image`, RGBA8; the shader uses it as is) |
| `ivec2 board_cells` | Board size in cells |
| `float cell_size` | World size of a cell |
| `vec4 apron_color` | Colour outside the board |

The shader turns the fragment's world X/Z into a cell: inside the board it reads `terrain_map`, outside it uses
`apron_color`.

## 2. Highlights

### 2.1 Layers

Layers are listed in draw order: a later layer draws over an earlier one. Their look is data (the highlight
theme), so it can be retuned without code changes.

| Layer | Shows | Kind | Look |
|-------|-------|------|------|
| `deploy` | Deploy zones (turn 0, or the Zones toggle) | Area | Cyan tint, cyan outline |
| `ability_range` | Cells an ability can be aimed at | Area | Faint violet tint, violet outline |
| `reach` | Cells the selected unit can move to | Area | Light mint wash (the area reads lighter), pale lime outline |
| `pass_only` | Cells it can move through but not stop on | Area | Amber **hatching**, no outline |
| `zoc` | Enemy zone of control (ZoC toggle) | Area | Faint red tint, red **hatching**, thin red outline |
| `ability_area` | Cells an ability will hit | Area | Violet tint, bright violet outline |
| `path` | The previewed move path | Area | White **dots**, no tint |
| `attack_target` | Enemies the selected unit can attack | Footprint | Red-orange tint, red-orange outline |
| `active` | The unit whose turn it is | Footprint | Amber-gold tint, widest unit outline |
| `selection` | The selected unit | Footprint | Blue, narrow outline |
| `target` | The chosen enemy (attack preview) or the unit an ability is aimed at | Footprint | White tint, white outline, **pulsing** |
| `destination` | The chosen cells: the move destination, an attack's approach cells, the cell (or corpse) an ability is aimed at | Area | White tint, white outline, **pulsing** |
| `ping` | A unit tapped in the turn feed | Footprint | Bright cyan, widest outline, **pulsing** |

Theme values (`highlight_theme.tres`; colours are Godot `Color`s, alpha last; widths are fractions of a cell):

| Layer | Fill | Edge | Edge width | Pattern colour |
|-------|------|------|------------|----------------|
| `deploy` | 0, 0.9, 1, 0.2 | 0, 0.9, 1, 1 | 0.06 | |
| `ability_range` | 0.6, 0.2, 1, 0.14 | 0.6, 0.2, 1, 0.9 | 0.05 | |
| `reach` | 1.6, 2, 1.4, 0.4 | 1.2, 1.4, 0.6, 1 | 0.09 | |
| `pass_only` | none | none | 0 | hatch 1, 0.8, 0, 0.5 |
| `zoc` | 1, 0.1, 0, 0.12 | 1, 0.1, 0, 0.85 | 0.04 | hatch 1, 0.1, 0, 0.4 |
| `ability_area` | 0.6, 0.2, 1, 0.4 | 0.8, 0.3, 1.5, 1 | 0.07 | |
| `path` | none | none | 0 | dots 1.2, 1.2, 1.2, 1 |
| `attack_target` | 1, 0.1, 0, 0.25 | 1, 0.1, 0, 1 | 0.1 | |
| `active` | 0.85, 0.6, 0, 0.35 | 0.85, 0.6, 0, 1 | 0.18 | |
| `selection` | 0, 0.4, 1, 0.15 | 0, 0.4, 1, 1 | 0.06 | |
| `target` | 1, 1, 1, 0.35 | 1.3, 1.3, 1.3, 1 | 0.11 | |
| `destination` | 1, 1, 1, 0.35 | 1.3, 1.3, 1.3, 1 | 0.11 | |
| `ping` | 1, 1, 1, 0.1 | 0.3, 1.1, 1.3, 1 | 0.16 | |

Grid: black at alpha 0.12, 1 px, fading between 6 and 14 px per cell. Board edge: 0.95, 0.92, 0.8, 0.7, width 0.05.

Tuning notes: the overlay is unshaded but still goes through the battle tonemap (AgX), which compresses bright
colours towards white and desaturates them. So readable colours are **saturated and mid-bright** (a component
above 1 turns the colour pale, not more vivid), and only where white is the point (target, destination, path,
reach) are components above 1 used. The open ground is a light green, so tints that lighten read weakly: the reach
wash is a strong, over-bright mint so the area visibly lightens, and its outline is a pale lime that stands out
from the ground by brightness. The amber `active` colour is darker than a pure gold so that it does not blend into
the pale reach outline around the active unit.

- **Colour is never the only cue.** Layers that could be confused by colour alone also differ in pattern
  (hatching, dots) or motion (pulse).
- Overlapping layers blend in draw order; they never stack into muddy colour, because each cell is drawn once
  with all its layers combined.

### 2.2 Outlines: areas and footprints

- **Area** layers outline the region as a whole: a side of a cell gets an outline when the neighbouring cell on
  that side is not in the layer. Reach, the path, deploy zones and the like read as one shape.
- **Footprint** layers outline every unit on its own: a side also gets an outline when the neighbour belongs to
  another unit. Two attackable enemies standing side by side get two outlines, never one merged blob, and a 2x2
  unit is one square, not four.
- Units are always footprints (the active unit, the selection, attackable enemies, valid ability targets, the
  chosen enemy), and chosen *cells* are always the `destination` area. So every unit outline on a cell belongs to
  the unit standing there: a 2x2 unit's short move, whose destination overlaps the unit itself, never cuts lines
  through the unit's own outline.
- Outlines are bands **inside** the cell, starting at its border. Layers drawn later sit on the outer part of the
  band, so the active unit's wide gold outline with the narrow blue selection outline drawn over it reads as a
  double ring.
- Only the four side neighbours are checked, so an inner (concave) corner of an area shows a tiny notch. This is
  accepted.
- Outlines never get thinner than about a pixel and a half on screen, so they survive zooming out.

### 2.3 Ping

Tapping a unit's icon in the turn feed **pings** it: a pulsing outline around the unit for 2 seconds. The ping
survives the constant refreshes of the other highlights and ends by itself; a new ping replaces the previous one.
When the battle is rebuilt (a newly generated map, an army edit), any running ping is dropped and never shows on
the new board. Commanders are off the board, so pinging one shows nothing.

### 2.4 Rebuilding

Every new battle rebuilds the overlay at the new board's size, with every layer empty. Before that, nothing is
drawn.

## 3. Debug UI

The sandbox HUD mixes developer widgets with the real combat UI. A **Debug** toggle (the first row of the left
column, always visible, 52 px tall; **F3** does the same) shows or hides every developer widget at once. It is
shown by default. The toggle itself is never hidden.

- **Debug (hidden by the toggle):** the "Active unit" button, the hint / status text (including damage breakdown
  lines and "wait for the animations" messages), the ZoC toggle, the seed label, the map generator panel (Zones
  toggle, preset, size, seed, Generate, provenance) and, on turn 0, the deployment hint and the "Demo army" box.
- **Real (always shown):** unit info, round and turn status, the VP panel and its toast, missions, abilities,
  End turn, the order list (until the turn feed replaces it), the battle result, and on turn 0 the title, the
  deploying side and Ready.
- Hiding debug switches the **ZoC and Zones overlays off**; showing it again does not turn them back on.
- The choice survives a rebuilt battle (Generate, army edits): a hidden debug UI stays hidden, and widgets
  marked later start hidden while it is hidden. The HUD columns shrink to the visible content.
- Both HUD columns have a dark, nearly opaque panel (alpha 0.9) so text stays readable over the ground.

A widget is debug when it is in the node group `debug_ui` (`DebugUi.mark`; `SandboxHud.mark_debug` also hides it
at once while debug is hidden). New developer widgets only need that mark.
