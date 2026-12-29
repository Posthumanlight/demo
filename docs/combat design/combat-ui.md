# Combat UI

**Status:** Implemented (M15). Behaviour is covered by tests in `godot_files/tests/client/battle/highlights/`,
`godot_files/tests/client/battle/test_highlight_view.gd`, `godot_files/tests/client/battle/test_render_order.gd`,
`godot_files/tests/client/battle/hud/`, `godot_files/tests/client/test_sandbox_hover.gd`,
`godot_files/tests/client/test_sandbox_deployment.gd` and `godot_files/tests/client/test_sandbox_turn_panel.gd`.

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

Unit labels, site labels and damage popups float above all three and are never tinted by them (§1.4).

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

### 1.4 Draw order of see-through things

The overlay, marks on the ground, the see-through blocks, world labels and effects are all blended over what is already drawn, so their
order decides what tints what. Godot orders them by **render priority** first, and only then back to front by each
object's distance; the overlay is one quad over the whole board and each see-through terrain is one batch of blocks,
so their distance is the board's (or the forest's) centre, which says nothing about what is really in front. The
order is therefore fixed by priority (`RenderOrder`):

| Priority | What | Why |
|----------|------|-----|
| −3 | The overlay | First: everything else stands above the ground |
| −2 | Marks under other marks: the disc of the selected hero (world map) | Under its ring |
| −1 | Marks on the ground: base rings, site rings, flat icons | Over the highlights, under everything that stands |
| 0 | See-through blocks (forest), effects (VFX) | After the overlay and the marks, so the forest tints what lies under it; effects and blocks sort by distance between themselves |
| 1, 2 | World labels: outline, then text (unit and site labels, damage popups) | Last: no block or highlight ever tints them. They ignore depth anyway (they show over walls and figures), so they simply stay on top |

A new transparent visual picks one of these levels; a new world label uses `RenderOrder.world_label`.

**Marks on the ground** are round: a ring or a disc, with an outline or a picture if wanted. `GroundMark` makes them all: a flat
square of two triangles, on which a shader draws the circle. So they are smooth at any zoom, and a ring never gets thinner than
1.5 pixels. A site's ring is a little smaller than a unit's, so that both can be seen on one tile.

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
- Overlapping layers blend in draw order: each layer is alpha-composited over the ones before it, so colours do
  mix where layers overlap (keep fills light). Drawing each cell once with all its layers combined removes sorting
  and z-fighting between layers, not that mixing.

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
shown by default. The toggle itself is never hidden, and neither is the **Options** button beside it
([display-options.md](../ui/display-options.md)).

- **Debug (hidden by the toggle):** the "Active unit" button, the hint / status text (including damage breakdown
  lines and "wait for the animations" messages), the ZoC toggle, the seed label, the map generator panel (Zones
  toggle, preset, size, seed, Generate, provenance) and, on turn 0, the deployment hint and the "Demo army" box.
- **Real (always shown):** unit info, round and turn status, the VP panel and its toast, missions, abilities,
  End turn, the turn feed (§5), the battle result, and on turn 0 the title, the
  deploying side and Ready.
- Hiding debug switches the **ZoC and Zones overlays off**; showing it again does not turn them back on.
- The choice survives a rebuilt battle (Generate, army edits): a hidden debug UI stays hidden, and widgets
  marked later start hidden while it is hidden. The HUD columns shrink to the visible content.
- Both HUD columns have a dark, nearly opaque panel (alpha 0.9) so text stays readable over the ground.

A widget is debug when it is in the node group `debug_ui`. Mark new developer widgets with `SandboxHud.mark_debug`:
it adds the group (`DebugUi.mark`) and also hides the widget at once while debug is hidden, so a widget added later
follows the current state. Components outside the HUD do not mark themselves: the deployment panel lists its debug
widgets (`DeploymentPanel.debug_widgets()`) and the HUD marks them.

## 4. Previews and rejections

Attack and ability previews, and the reasons a target is refused, show in a small dark **tooltip at the pointer**
(`PointerTooltip`). It never takes taps or clicks and always stays inside the screen. It shows what matters for
the decision, the damage and the kills (e.g. `65 dmg, kills 5 of 8 | crit 20 %: 97 dmg, kills 8`); the damage
breakdown (modifiers, defence) stays in the debug status text.

### 4.1 Desktop: hover, then one click

- Moving the mouse over an enemy the active unit can attack (from where it stands, or after a move) **previews
  the attack at once**: the approach path, the chosen enemy outlined and pulsing, and the tooltip at the cursor,
  following it. **One click** on that enemy attacks (moving first if needed).
- While an ability is being aimed, hovering a valid target (a unit, or a cell for cell-targeted abilities)
  previews it the same way: the area it would hit and the tooltip at the cursor. One click uses it.
- Moving off the enemy (or the target) drops the preview: back to the selected unit, tooltip hidden.
- Hovering an enemy it can't attack (out of range even after a move, no line of sight) or an invalid ability
  target shows the **reason** in the tooltip at the cursor for a moment (1.5 s); nothing else changes. A reason
  shows once per target the cursor enters, not on every mouse movement.
- **Moves stay two clicks** (click a cell to preview the path, click it again to move): only attacks and ability
  targets preview on hover.
- Hover is ignored while events play, after the battle, when it is not the player's own active unit (inspecting
  another unit, a commander's turn without an ability being aimed), and while a preview made by a click or tap is
  shown (a click on another enemy pins its preview, as on touch).
- Only real mouse movement with no button held is hover: mouse motion that a touch screen emulates and a camera
  drag (right button) never preview. Hover never stops the camera inputs from seeing the movement.

### 4.2 Touch: tap to preview, tap again to confirm

- Tapping an enemy (or an ability target) previews it as before; the tooltip is **pinned beside the target**
  (just above its footprint on screen, `SandboxController.TIP_LIFT` = 1.4 world units above the centre) and adds
  "Tap again to attack" (or "Tap again to confirm" for an ability). Tapping the same target again confirms.
- A tap on a target that is refused shows the reason in the tooltip where the tap landed, for a moment.

### 4.3 When the tooltip hides

- On any confirm (the attack or ability starts playing), when the preview is dropped (the cursor left the target,
  a tap elsewhere, the ability cancelled), whenever the turn changes, or the battle is rebuilt (Generate, an army
  edit: a battle that opens in turn 0 has no turn change to hide it).
- A rejection without a pointer position (End turn refused, an order interrupted while it played, a missing
  ability) goes only to the debug status text, never to the tooltip. "Wait for the animations" messages are debug
  only too.

### 4.4 Rejection wording

The tooltip speaks to the player: a short reason, never the simulation's own message (which names unit ids and is
meant for developers; it stays in the debug status text). The wording comes from the order's result code
(`RejectionText`):

| Result | Tooltip |
|--------|---------|
| Out of range | Out of range |
| No line of sight | No line of sight |
| An attack that could move first, but no reachable cell is in range with line of sight | Can't reach an attack position |
| Not a living unit, the unit itself, a target the ability does not allow | Not a valid target |
| Not hostile | Not an enemy |
| An ability cost (energy, Tactics Points) that can't be paid | Can't pay the cost |
| Cooldown running | On cooldown |
| Action / move already used | Already acted this turn / Already moved this turn |
| Not the actor's turn | Not this unit's turn |
| No room to bring a stack back | No room to place it |
| The battle is over | The battle is over |
| Outside the deploy zone | Can't deploy there |
| Anything else | Can't do that |

A tap on an aimed ability with nothing to aim at shows "Tap a target for <ability>".

**Turn 0** works the same way: a tap on a cell the selected unit can't be deployed to shows "Can't deploy there" in
the tooltip where the tap landed (the debug status keeps the full message). Ready pressed while events play or during
the hand-over pause ("Wait a moment, then press Ready again.") stays in the debug status only.

In code: `SandboxController` emits `attack_previewed(preview, attacker, anchor, hovered)`,
`ability_previewed(ability, preview, anchor, hovered)`, `order_rejected(message, anchor, tip)` (`message` for the
debug status, `tip` = the player's wording; `NO_ANCHOR` = no pointer, `tip` empty) and `preview_cleared`;
`DeploymentController.order_rejected(message, anchor, tip)` has the same shape. `BattleSandbox` routes them to
`SandboxHud.show_preview_tip` / `show_rejection_tip` / `hide_tip` (text from `SandboxHud.attack_tip_text` /
`ability_tip_text`, `RejectionText`) and to the debug status, and hides the tip when it rebuilds the battle.

## 5. Turn-order feed

A strip of actor icons at the **bottom centre** of the battle screen shows who acts, in the HoMM5 manner. It
replaces the old text list of the turn order. It is real combat UI (never hidden by the Debug toggle), and it is
hidden during turn 0 (deployment), when nobody takes turns yet.

### 5.1 What it shows

- **Collapsed** (the default): the actor whose turn it is (a big icon) and the next one. When the active actor is
  the last of the round, an **"End of round"** tile takes the second place.
- **Expanded**: every turn still to come **this round**, then the "End of round" tile. Later rounds are never
  forecast (the order of the next round depends on what happens in this one).
- An expand button (52 px, `▸` to expand, `▾` to collapse) sits at the strip's right end. The choice is kept when
  the feed refreshes (after every turn) and when the battle is rebuilt (Generate, army edits).
- The entries are the round's remaining turns in order, active first (`TurnState.remaining()`): actors that left the
  battle (dead stacks, a commander whose side is gone) are skipped, and an actor with an **extra turn** appears again
  where that turn falls.
- The feed refreshes when the turn changes (after events have played). Before the battle starts and once it is over
  it shows nothing.

### 5.2 Icons

Until units have portraits, each icon is a placeholder:

| Part | Meaning |
|------|---------|
| Dark square, **side-colour frame** | The actor's side (the same palette as the units' base rings) |
| Two letters | Initials: the first letter of each of the first two words of the name, upper-case ("Magi Noviate" -> MN); a one-word name gives its first two letters ("Assassin" -> AS) |
| Count badge, bottom right | Creatures in the stack (units only) |
| "Cmd" badge, top left | A commander |
| Size | 64 px; the active actor's icon is 80 px with a wider frame |

On desktop, hovering an icon shows the actor's name, count and id as a tooltip ("Assassin x10  #3"); nothing
depends on it.

### 5.3 Tapping an icon

- A **unit**: it is inspected exactly as if it were tapped on the board (selection outline, its info in the unit
  panel; the active unit gets its orders back) and **pinged** (§2.3: a pulsing outline around it for 2 seconds). The
  camera does not move.
- A **commander**: its info shows in the unit panel; nothing is pinged (commanders are off the board).
- Taps are ignored while events play.

### 5.4 Layout

- The strip is centred between the two HUD columns, a margin above the bottom edge, and never overlaps the columns:
  at 1280x720 and on a 19.5:9 phone in landscape (e.g. 2340x1080), whatever the columns hold and at every UI size
  ([display-options.md](../ui/display-options.md) limits the UI size to what leaves room for the collapsed strip). Sizes
  given in px here are canvas units at 100 %.
- It is only as wide as its content. When the content is wider than the space between the columns (expanded on a
  narrow screen), the icons **scroll horizontally** (touch drag, mouse wheel or the scroll bar) and the expand button
  stays in place.
- Only the strip takes taps: the board to its left and right stays tappable. The feed takes no keyboard focus (the
  arrow keys pan the camera).
- The strip uses the HUD columns' dark panel (alpha 0.9), so it reads over the ground.

In code: `TurnFeedModel.entries(state)` builds the `TurnFeedEntry` list; `TurnFeed` (in `SandboxHud.turn_feed`)
draws `ActorIcon`s and emits `actor_tapped(actor_id)`; `BattleSandbox` routes a unit to
`SandboxController.inspect(id)` and `HighlightView.ping`, a commander to `SandboxHud.show_commander`.
