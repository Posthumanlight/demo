# World map view

**Status:** Implemented (`client/adventure/world/`, shown by the map preview and the match screen). Objects are placeholder
blocks until there are models; heroes are animated models, and guards the units they are.

How the adventure map ([adventure-map.md](adventure-map.md)) looks and is touched: the size of everything on it, the
camera, the two looks, the terrain's shape and decoration, and which tile a tap means. Presentation only: nothing here
changes a rule or is stored in a map. How the graphics are made, and what they cost, is in
[docs/art/strategic-map-graphics.md](../art/strategic-map-graphics.md).

---

## 1. Scale

1 tile = 1 world unit. A hero is 1.3 high.

| Object | Footprint | Height | Object | Footprint | Height |
|---|---|---|---|---|---|
| City | 5×5 | walls 1.3, keep 3.4 | Storehouse | 2×1 | 1.1 |
| Control node | 2×2 | walls 0.9, keep 2.0 | Mercenary camp | 2×1 | 1.0 |
| Gold mine, ironworks, quarry | 2×1 | 1.2 | Village | 2×1 | 0.9 |
| Market | 2×2 | 1.2 | Training ground | 2×1 | 0.8 |
| Watchtower | 1×1 | 1.6 | Farm | 2×1 | 0.7 |
| Guard, up close | 1×1 | 1.3 | Chest / piles | 1×1 | 0.4 / 0.35 |

- Footprints and entrances are rules ([items-and-map-sites.md](items-and-map-sites.md) §6); heights are looks.
- **Height rule: nothing hides more than 1 tile of ground behind it at the closest zoom**, seen in the middle of the
  screen (towards the top edge the view is flatter and hides more). A point `depth` tiles in front
  of the north edge of its footprint is at most `(1 + depth) × tan(pitch)` high. This is why a city is low walls around a
  tall keep, and why it holds for mountains too.
- Until there are models, every object is a block of its real size with a letter. In the map preview a stand-in hero stands at
  each start city's entrance, for scale only.

### 1.1 Guards

- Up close a guard is its army's leading unit ([neutrals.md](neutrals.md) §3), standing still in a **light grey ring** with a dark
  outline, which can be seen on every ground. A guard can be the same unit as a hero; heroes have a ring in their player's
  colour and a name. Units of 2×2 and more are shrunk to 1.4 tiles.
- From camera distance 40 on it is a **flat icon** on its tile: crossed swords on a light grey disc (a placeholder). Below 37 it is
  the unit again. A wide view can hold dozens of guards.
- A figure is tapped like a hero, an icon only where it lies.
- Tips, the battle window and the map preview name the whole army.

### 1.2 During a match

- **Heroes** are animated models with a ring in their player's colour and their name. They turn into every step and run about
  ten tiles a second. The selected one stands on a light disc.
- **Flags** in the owner's colour stand at the south-east corner of everything that belongs to a player.
- **The route** of the selected hero is a mark per tile with a dark rim: green for today, white for later days, a red diamond
  where a fight or another player's army stops the hero, gold for the target.
- Taken pickups and beaten guards disappear.

---

## 2. Camera

The battle camera's rig and controls ([camera.md](<../combat design/camera.md>)) with their own tuning:

- Field of view 35°. Looks down at 55° up close and 74° from far away.
- Nearest distance 18: about 20 tiles across the screen. Farthest: the whole map fits.
- **No rotation.** Every entrance is on the south side, so a fixed heading keeps them all visible.

---

## 3. Two looks

One continuous zoom, two looks:

| | 3D look | Strategic look |
|---|---|---|
| When | close | from camera distance 62 on (about 70 tiles across); back to 3D below 56 |
| Ground | textured land, mountains, water | flat, tinted by region |
| On it | objects, guards, forests, ruins, heroes | the territory graph: cities, control nodes, links, region names; heroes as round tokens with their initial, over everything else |

- The gap between 56 and 62 stops the picture flickering when the zoom hovers around the switch.
- The region tint grows from nothing at distance 45 to its full strength at 62, so the switch is not a jump.
- A button jumps between the looks. A map that fits on the screen from less than 62 away never turns strategic.
- **Grid:** thin lines on walkable tiles, on by default. A button turns it off. It fades when zoomed out.
- **Borders are always shown**, whatever the grid button says. A bold dark line, a third of a tile wide, separates two
  territories; a wider one in darkened region colours separates two regions. Up close they are drawn on walkable
  land only, because elsewhere the mountain, water, forest or ruin is the border; there they appear together with the
  region tint. They never get too thin to see when zoomed out.

---

## 4. Terrain

**The land is flat; only mountains rise.** All walkable land lies at height 0, and so does water, which is drawn into the
ground with a dark bank and foam. Where an army can walk is visible at a glance.

| Terrain | Ground | Relief | Decoration per tile |
|---|---|---|---|
| grass | grass | flat | bush 6 %, rock 3 % |
| dirt / sand / snow | dirt / sand / snow | flat | rock 6 / 4 / 3 % |
| rough | rough | flat | rock 60 % (1–2), bush 15 % |
| forest | forest floor | flat | broadleaf 2–3 (at most 0.9 high, near the tile's edge), bush 20 % |
| swamp | mud | flat | reeds 70 % (1–3) |
| road | road strip over the region's base terrain | flat | – |
| mountain | rock | up to 3.4 | – |
| water | riverbed, covered by water | flat | – |
| dense forest | forest floor | flat | conifer 4–5 (1.2–1.5 high) |
| ruins | rubble | flat | ruined wall 70 %, column 80 % (1–2), rock 40 % |

- **What blocks an army is always a terrain** (mountain, water, dense forest, ruins). Bushes, rocks and trees on walkable
  tiles are decoration and stay low.
- Decoration keeps clear of roads, crossings, footprints, visit tiles and guards. It is worked out from the map's seed,
  the same for everybody, and is not stored in the map.
- Terrains blend into each other along a wavy edge. It strays from the tile's edge by less than a quarter of a tile on
  most of the land and by about half a tile at most. Shores are round and reach at most a third of a tile into a walkable
  tile. The tile grid stays readable.
- **Mountains are one mass of rock**, never rocks standing on a hill: their peaks are part of the relief.

**Relief formula.** `D(tile)` = distance in tiles to the nearest tile that is not a mountain (edge tile = 1, others 0).
`B(p)` = `D` interpolated between tile centres. Height = `2.2 × max(B − 0.5, 0) × ruggedness`, at most 3.4, never above
the height rule of §1 (`depth` counted from the north edge of the mountain), and exactly 0 anywhere on or touching a tile
that is not a mountain. The ruggedness is a noise between 0.4 and 1.8 that changes about every 1½ tiles; it makes the
peaks and saddles of a ridge.

Two mountain tiles that touch only diagonally therefore show a gap between them. That is right: an army may walk through
it.

---

## 5. Tapping

**What you see is what you tap.** In the 3D look a tap means the first thing under the finger:

- An object's block selects the object: a city's keep means the city, not the land behind it.
- A mountain slope selects the mountain, not the tile behind it.
- A tree, bush, rock or ruin selects the tile it grows on. Its real shape counts, so land seen between two trees can still
  be tapped.
- Everything else is the ground that is seen there.

In the strategic look only the flat ground counts. The scenery beyond the map's edge is no tile.

---

## 6. Open questions

- Rivers are borders, not flowing water: a river can end at a mountain. Real rivers with bridges would change links and
  fairness, and are a separate milestone.
- Ownership colours, fog of war and a minimap come with the match state.
