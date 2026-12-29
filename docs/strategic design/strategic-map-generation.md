# Strategic map generation

**Status:** Implemented for 2–4 players (`sim/adventure/gen/`, the preview in `client/adventure/`). Items marked
**Proposed** are listed under *Open questions*.

A match needs an adventure map ([adventure-map.md](adventure-map.md)). It is either hand-made or generated from a
**template**: a small JSON file that says which regions exist, roughly where they lie and how they connect. The
generator turns a template and a seed into a finished map with borders, crossings, roads, nodes, objects and guards.

---

## 1. Goals

1. **Always a correct map.** The tiles realise exactly the territory graph the map declares, and every node and object
   can be reached. A map that breaks a rule is never handed out.
2. **Fair, not mirrored.** Every start region gets the same specification but its own shape. Differences are measured
   and kept within a tolerance (§6).
3. **Templates are data.** A new kind of map is a JSON file, without code.
4. **Stable proportions.** A territory has the same size and the same number of objects on every map; bigger templates
   make bigger maps.
5. **Deterministic.** The same template, seed and generator version give the same map. Integer maths only.

Not included: underground levels, naval movement, a map editor for players.

---

## 2. Proportions

| | Control-node territory | City territory |
|---|---|---|
| Walkable tiles | about 220 | about 346 |
| Objects, guards included | 8–10 | 14–18 |

- A typical region has **1 city and 3–5 control nodes**: about 1,200 walkable tiles.
- About 70 % of a map is walkable. The rest is mountains, water and the map's edge.
- **The map's size follows from its template:** the walkable tiles of all territories ÷ 70 %, as a square whose side is
  rounded to the nearest 8 tiles.

| Regions | Map | Players |
|---------|-----|---------|
| 3 | 72×72 | 2 |
| 7 | 112×112 | 3 |
| 9 | 128×128 | 4 |

---

## 3. Templates

```json
{
  "format": 1,
  "id": "border_duel",
  "name": "Border Duel",
  "description": "Two homelands and a contested middle.",
  "regions": [
    {"id": "west", "name": "Alderfell", "at": [15, 50], "start": 1, "cities": 1, "nodes": 4,
     "theme": "grassland", "content": "home", "guard": 1},
    {"id": "middle", "name": "The Scar", "at": [50, 50], "cities": 1, "nodes": [3, 5],
     "theme": "badlands", "content": "rich", "guard": 3},
    {"id": "east", "name": "Bryndale", "at": [85, 50], "start": 2, "cities": 1, "nodes": 4,
     "theme": "grassland", "content": "home", "guard": 1}
  ],
  "connections": [
    {"from": "west", "to": "middle", "crossings": 2, "guard": 3},
    {"from": "middle", "to": "east", "crossings": 2, "guard": 3}
  ]
}
```

**Region**

| Field | Meaning |
|-------|---------|
| `id`, `name` | Stable id and the name players see. The layout is turned and mirrored at random, so a name should not mention a direction. |
| `at` | Rough position of its centre, in percent of the map (x, y). |
| `start` | The player slot that starts here. Leave it out for a neutral region. |
| `cities` | Number of cities, 0–3. |
| `nodes` | Number of control nodes, 0–12, or a range `[min, max]` rolled per map. |
| `theme` | Terrain look (§5.1). |
| `content` | Which objects it holds (§5.2). |
| `guard` | Strength level of its neutral guards, 0–5. 0 = unguarded. |

**Connection**

| Field | Meaning |
|-------|---------|
| `from`, `to` | Region ids. |
| `crossings` | 1 or 2 passages. |
| `guard` | Strength level of the guard in each passage, 0–5. 0 = open. |

**Rules a template must follow**

- Region ids are unique; a pair of regions has at most one connection, and never a region with itself.
- Starts are exactly 1, 2, … N, with N ≥ 2. The player count is N.
- Every region can be reached from every other through the connections.
- Every region has at least one city or control node; the whole map has at most 254 territories.
- With every `nodes` range at its maximum, the map is at most 192 tiles wide (about 110 territories of the normal size).
- `id` uses only `a-z`, `0-9` and `_`, and is the file name.
- Themes and content profiles exist.
- **Start regions match** in `cities`, `nodes`, `content` and `guard`, and their themes' base terrain costs the same to
  cross. The number of nodes and the list of objects are then rolled **once** and used for all of them.
- Unknown fields are errors, so a typo is found when the file is loaded.

Every mistake is reported with its place in the file, for example `regions[2].at: expected 2 integers from 0 to 100`.

**Shipped templates:** `border_duel` (2 players, 3 regions), `three_crowns` (3 players, 7 regions), `four_corners`
(4 players, 9 regions).

---

## 4. Steps

```
layout → regions → territories → borders → nodes → roads → obstacles → terrain → objects → guards
       → map → checks → fairness → accept | next attempt | best so far
```

| Step | What it does |
|------|--------------|
| **Layout** | Rolls the node counts, computes the size, turns or mirrors the whole layout (8 ways) and moves every region's position by up to 4 %. |
| **Regions** | Grows all regions from their positions at the same pace, then divides the land again, with regions that came out too large starting later, until the sizes fit. Connected regions must end up touching. |
| **Territories** | Spreads the nodes over each region and grows territories the same way. The city takes the most central place. |
| **Borders** | Decides which territories are linked, raises barriers between the others, and cuts the crossings (§4.1, §4.2). |
| **Nodes** | Puts each node on the most interior free spot of its territory. |
| **Roads** | Joins the nodes of each region along linked territories, and runs through every crossing. |
| **Obstacles** | Fills land with extra barriers until each territory has its target size. Never on or next to a road, node or crossing, nor near an open border; every open link keeps a free way between its two nodes. |
| **Terrain** | Paints the theme's base terrain and patches, and one kind of barrier per stretch of blocked tiles (§5.1). |
| **Objects** | Rolls the content profile and spreads the objects. |
| **Guards** | One in every guarded crossing, then the most valuable objects. |

### 4.1 Links and ridges

- Territories that touch along at least 5 tiles **inside a region** may be linked. A random set of links always connects
  the whole region; every other candidate is linked with a 70 % chance.
- A linked border is open land. Between two territories that touch but aren't linked stands a ridge, so that not even a
  diagonal step leads across.
- **Between regions** the ridge is two tiles thick and only crossings lead through.

### 4.2 Crossings

A crossing is a straight corridor, 3 tiles wide and 6 long, half in each territory, with walls on both sides. Its guard
stands on the centre tile and is next to all three lanes, so no army gets past without a fight. A second crossing of the
same connection joins two other territories, as far from the first as possible.

The place is random between neutral regions. For start regions the generator picks one distance per map and takes the
places that come closest to it, so every player's city is about equally far from its nearest crossing. Distances are
measured from the spot the city will get: from its entrance, around its walls.

### 4.3 Placing objects

An object may only stand where its footprint **and the ring of tiles around it** are free land of one territory, off the
road (the ring may touch a road). One can always walk around such an object without leaving the territory, so objects
never cut a territory in two. Nothing but its guard stands inside a crossing.

### 4.4 Guard strength

The generator sets a number; which units it makes is worked out from it ([neutrals.md](neutrals.md) §3).

- Crossing: 200 × the connection's `guard` level.
- Object: region `guard` level × (100 + value ÷ 10). A gold mine (value 1500) at level 1 has a guard of strength 250.
- Guards of objects stand at least 2 tiles from roads and node entrances: the roads inside a region are always free.

---

## 5. Themes and content

### 5.1 Themes

Patches are shares of the region's open tiles; barriers are shares (in %) of its blocked tiles.

| Theme | Base | Patches | mountain | water | dense_forest | ruins |
|-------|------|---------|----------|-------|--------------|-------|
| Grassland | grass | rough 8 %, forest 14 % | 45 | 25 | 25 | 5 |
| Badlands | dirt | rough 25 % | 85 | – | – | 15 |
| Desert | sand | rough 12 % | 70 | 15 | – | 15 |
| Marsh | grass | swamp 25 %, forest 10 % | 15 | 55 | 25 | 5 |
| Snowfield | snow | forest 15 % | 75 | – | 25 | – |

**A barrier is one thing along its whole length**: a mountain range, a river or lake, a dense forest or a field of ruins.
A **stretch** is a connected group of blocked tiles that separates the same two territories, or lies inside one:

1. Every blocked tile counts to its nearest territory. Its key is that territory plus the lowest different one among the
   territories its 8 neighbours count to (or itself twice).
2. Connected blocked tiles (8 directions) with the same key are one stretch.
3. The back of a thick barrier belongs to it: a stretch inside one territory joins the stretch between two territories
   that most of its tiles touch, if at least half of its tiles touch any. A lake that only meets a mountain range with
   one side stays a lake.
4. Stretches under 5 tiles join their largest neighbour stretch.
5. A stretch belongs to the region holding most of its tiles. Largest first, each stretch gets the terrain of that
   region's theme that is furthest below its share (ties: id order).
6. The map's edge keeps the theme's most common barrier.

Painting never changes *which* tiles are blocked, so it can't change a link or a distance.

### 5.2 Content profiles

Counts per territory. *Guarded* is the share of the objects (without the node) that have a guard.

| Profile | Territory | Sites | Buildings | Pickups | Guarded | Always |
|---------|-----------|-------|-----------|---------|---------|--------|
| Home | control node | 2 | 1–2 | 3 | 25 % | |
| | city | 3–4 | 2 | 4 | 25 % | gold mine, farm |
| Standard | control node | 2 | 2 | 3 | 30 % | |
| | city | 4 | 3 | 5 | 30 % | gold mine |
| Rich | control node | 2–3 | 2 | 4 | 40 % | |
| | city | 4–5 | 3 | 6 | 40 % | gold mine |

---

## 6. Checks and fairness

**Checks.** A map must pass all of them:

- the structure rules of [adventure-map.md](adventure-map.md) (one node per territory, connected territories, the tiles
  realise exactly the declared links, crossings lie where the map says and their guards stand on the centre, everything
  reachable);
- every territory has its target size within 20 %;
- every connection has its number of crossings, and a guard in a crossing really closes it;
- every territory holds the objects that were rolled for it.

The checks read only the finished map, so hand-made maps can use them too.

**Fairness** compares the start regions. Spread = (largest − smallest) ÷ largest.

| Measured per start region | Tolerance |
|---------------------------|-----------|
| Travel cost from the city to the 3 nearest control nodes of its region | 25 % |
| Travel cost to the nearest crossing | 25 % |
| Travel cost to the nearest other start city | 25 % |
| Walkable tiles | 15 % |
| Total value of its objects | 0 % |

**Attempts.** The generator tries up to 8 times. It returns the first map that passes the checks and stays within the
tolerances; if no attempt is fair enough, it returns the correct map with the smallest spread and says so. If no attempt
even passes the checks, it returns an error with the reasons, and the host picks another seed or template.

**Measured** (generator version 2, seeds 1–50 of each template, development PC with six generators running at once):

| Template | Failed | Fair | Attempts per map | Time per map | Largest file |
|----------|--------|------|------------------|--------------|--------------|
| `border_duel` (72×72) | 0 | 50 of 50 | 1.4 | 1.0 s | 5 KB |
| `three_crowns` (112×112) | 0 | 50 of 50 | 2.4 | 3.6 s | 14 KB |
| `four_corners` (128×128) | 0 | 48 of 50 | 2.7 | 4.7 s | 17 KB |

The slowest map took 15 s (all eight attempts). `tools/worldgen_preview.gd --sweep` repeats the measurement.

---

## 7. The map file

A map is stored once per match and never changes. Owners, taken pickups and beaten guards are match state, saved
separately, so a day's save stays small.

- Extension `.mwmap`: a short header (format version, checksum) and the compressed map. Damaged files are recognised
  before they are read.
- Terrain, objects and themes are stored by id. A map that uses an object the game no longer has reports which one.
- The file also names its template, seed and generator version. Maps are stored, never generated again from the seed, so
  a newer generator doesn't change an old match.
- Hand-made maps use the same format.

---

## 8. Preview

The map preview (the battle sandbox's debug button *World map*) generates, saves and opens maps. Pick a template and a
seed, then *Generate*; it runs in the background, and leaving the screen stops it. Saved maps go to `user://maps/` as
`<template>_<seed>.mwmap`, with a number behind the name if a different map already has it; opening one checks it first
and shows what is wrong instead of a broken map.

The map is shown as it looks in the game ([world-map-view.md](world-map-view.md)): textured land with every object at its
real size up close, and from far away the strategic view, with regions as coloured areas with their names, cities and
control nodes as circles, and lines for the links between them (crossings are thick lines with the strength of their
guard). One button glides between the two, another one turns the tile grid on and off. Tapping something shows what it is. *Play* starts a match on the
map ([match-screen.md](../ui/match-screen.md)). *Options* opens the display options ([display-options.md](../ui/display-options.md)).

---

## 9. Open questions

- Tolerances of §6 and all object counts are first values, to be tuned by playing. **Proposed.**
- Should players see the template's name and layout before the match starts? (Proposed: yes, the global view without
  objects.)
- Player-made templates: the loader is strict enough for them; the folder and the menu come later.
- 5–8 players: needs new templates (about 176×176 tiles), no new rules.
