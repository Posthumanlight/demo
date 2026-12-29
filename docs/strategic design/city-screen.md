# City screen

**Status:** Draft. Nothing is built. Items marked **Proposed** are defaults chosen while writing; they are listed in §10.

The city screen shows one of the player's cities as a 3D town, in the manner of Heroes of Might and Magic V: every building
that has been built stands in the town, and the camera flies between them.

This doc owns how a city looks and is used. What a building costs, needs and does will belong to `buildings.md`; who owns a
city and what it earns to `control-nodes-and-cities.md` (both planned, [strategic design](<../strategic design/README.md>)).

---

## 1. What it is for

The towns of HoMM V worked as **mood setters**: the flying camera and the 3D layout make the player feel they are in a place.
That is the purpose of this screen, and it settles doubtful cases:

1. **Mood first.** Arriving in the city is a moment, not a menu opening.
2. **Never in the way.** A day's orders take a few minutes on a phone (strategic-overview.md, pillar 6). Every camera
   movement can be cut short, and anything one can do in the city takes few taps.
3. **The town is the record of what was built.** An empty place, a building and its upgrade differ at a glance.

**Not goals:** walking freely through the town, placing buildings oneself, inhabitants with a life of their own, sieges in
this scene.

**It has failed if** players dread opening it because it is slow, or if they only ever use the list and never look at the town.

---

## 2. Approach

| Way | For | Against |
|---|---|---|
| **3D scene per faction, composed by hand (chosen)** | Flying camera, real depth; buildings appear one by one; uses the Meshy models | One composed scene and about a dozen models per faction |
| Painted 2D town with layers (HoMM III) | Cheapest to draw | No camera, no depth, so not what this screen is for; a second art style beside the 3D units |
| 3D rendered to pictures beforehand | Fine detail at low cost | The camera is fixed; every change means rendering again |

**One model per building**, never one model of a whole city: buildings appear one at a time, are upgraded and are tapped.

---

## 3. The town

### 3.1 The buildings

| Place | Building | States |
|---|---|---|
| `main` | Main building | levels |
| `unit_1` … `unit_7` | One building per unit tier | empty, built, upgraded |
| `market` | Market | empty, built |
| `law` | Law research | empty, built |
| `manpower` | Manpower building | empty, built |
| `spare_1` … `spare_5` | Additional buildings, e.g. walls or a faction's special building | empty, built |

That makes 11 known buildings and 5 spare places: **16**. An upgrade changes the building in its own place. The five spare
places are different in size and position, so that a later building can choose. A place that has no building in the rules is
drawn as ordinary town ground, not as an empty plot.

### 3.2 Layout

The town climbs a hill in four terraces toward the main building, which is the tallest thing in sight. Unit buildings stand
around it and grow with their tier. What serves the whole empire (market, law, manpower) stands in front, near the camera.

```
                          [ main ]                      height 13
              [spare_1]              [unit_7]           height 11
        [unit_5]                            [unit_6]    height 9
   [unit_1]  [unit_2] [spare_4][spare_5] [unit_3]  [unit_4]     height 4
     [spare_2]    [law]    [market]    [manpower]   [spare_3]   height 0
                          camera
```

Starting values, in metres. `x` runs to the right, `z` toward the camera; `ground` is the height of the terrace.

| Place | x | z | Ground | Width and depth | Building height |
|---|---|---|---|---|---|
| `main` | 0 | −24 | 13 | 12 | 16 |
| `unit_1` | −29 | −3 | 4 | 7 | 6 |
| `unit_2` | −17 | −5 | 4 | 7 | 7 |
| `unit_3` | 17 | −5 | 4 | 7 | 8 |
| `unit_4` | 29 | −3 | 4 | 7 | 9 |
| `unit_5` | −25 | −17 | 9 | 8 | 10 |
| `unit_6` | 25 | −17 | 9 | 8 | 11 |
| `unit_7` | 13 | −21 | 11 | 8 | 15 |
| `market` | 0 | 12 | 0 | 9 | 5 |
| `law` | −13 | 10 | 0 | 7 | 8 |
| `manpower` | 13 | 10 | 0 | 8 | 6 |
| `spare_1` | −13 | −21 | 11 | 7 | 9 |
| `spare_2` | −26 | 10 | 0 | 7 | 6 |
| `spare_3` | 26 | 10 | 0 | 7 | 6 |
| `spare_4` | −6 | −7 | 4 | 7 | 6 |
| `spare_5` | 6 | −7 | 4 | 7 | 6 |

**Checked by calculation**, with all 16 places filled with plain boxes, on the smallest canvas the game allows (820×460 units):

| Camera | Least visible building | Smallest side of a building on screen |
|---|---|---|
| Overview | 97 % visible | 63 units |
| Turned 25° to either side | 93 % | 66 units |
| Turned 35° to either side | 82 % | 66 units |

The table counts what other buildings hide. When the view is turned, a front building also reaches the lower edge of the
screen and is partly cut off there; that is acceptable, or the overview steps back while turning.

A touch target needs 52 units. The boxes stood alone: terrace walls, scenery and HUD were not part of the check, nor were
empty plots, which are flat and therefore smaller. An empty plot carries a sign at least 52 units high that can be tapped.

### 3.3 Scenery

Terraces, walls, streets, stairs, trees and the land behind belong to the faction's scene and are always there. The scene is
only ever seen from the front (§4), so nothing is modelled behind the hill. The first faction is the Empire: brass and deep
red, Greek, Roman and Byzantine shapes ([empire.md](../factions/empire.md)). Other factions may lay out their town
differently; they need the same places, not the same positions.

---

## 4. Camera

The camera always moves between composed views (**shots**). A shot is a point to look at, a heading, a pitch and a distance.
There is one for the overview, one for the arrival, and one per place.

| Moment | What the camera does | Proposed values |
|---|---|---|
| **Arrival**, first visit to a city in a match | Starts low at the gate, rises over the market and settles in the overview | 4 s |
| **Arrival**, later | A short push in to the overview | 1 s |
| **Tap a building** | Glides there in a shallow arc: back a little, across, and in | 0.9 s |
| **Tap another building** | Flies directly from one to the other | 0.9 s |
| **Back** | Glides to the overview | 0.7 s |
| **Drag** | Turns around the point looked at | overview: 35° to each side, pitch 15–40° |
| **Pinch or wheel** | Moves nearer or farther | overview: 40–70 m |
| **Nobody touches anything** for 8 s | Drifts slowly from side to side, and the HUD fades out | 4° in 20 s |
| **Something is built** | Glides to the place and watches it rise | 0.9 s + 2 s |

Overview: looks at (0, 9, −7) from 66 m away, pitch 24°, field of view 45° (vertical). On screens narrower than 16:9 it stands
farther back, so that the outermost places stay in view (76 m on 4:3).

- **Any touch ends a flight** the player did not ask for (arrival, drift, building). A tap that ends one does nothing else.
- A tap during a glide redirects it from where the camera is. It never jumps, and it never has to be waited for.
- Close to a building, dragging turns 25° to each side. The view springs back to the limits softly.
- When a panel covers half the screen, the building looked at sits in the middle of the free half.
- Buildings right in front of the camera on its way are avoided by the arc, not faded out.

The map's `CameraRig` is not used: it looks at points on flat ground, ties pitch to zoom and has no control for turning. The
town gets its own small camera with the same kind of easing.

---

## 5. Mood

Listed by how much each adds for its cost. The first four are part of the grey-block version (§9), because without them the
camera cannot be judged.

1. **Light.** Late afternoon: one low, warm sun with long shadows and cool ambient light. Each faction has its own hour.
2. **Depth.** Three layers behind the town (hills, far mountains, sky), each paler than the one before. They are painted
   flat and need no fog.
3. **Scale.** The main building towers over the camera at arrival; small things (stairs, doors, carts) show how large it is.
4. **A calm HUD** that disappears while nobody touches the screen.
5. **Life.** Smoke, waving banners, birds, glowing windows and braziers. Few moving things, always the same places.
6. **Traces of what was built.** Each unit building shows its unit: one figure in an idle pose at the door, from the existing models.
7. **Sound.** Wind, bells, a forge when the camera is near it, and a theme per faction. The game has no sound yet. This is
   likely the largest single gain in mood after light, so plan for it when sound arrives.

Light is not baked into the scene: buildings come and go, and baked shadows of a building that is not there would remain.
Soft shading in corners is painted into the models' textures.

---

## 6. Using it

### 6.1 Opening and leaving

A city opens when a hero visits it, by tapping an own city on the map, and from the list of cities in *Kingdom*. **No hero has
to be there** to build. *Leave*, Esc and Android's back button return to the map exactly as it was; a first press closes an
open panel. Foreign cities do not open. **Proposed:** arrows switch between own cities.

### 6.2 Overview

```
+----------------------------------------------------+
| Gold 500 Metals 5 Mater. 5 Food 20 Men 10   Day 3  |
|                                                    |
|                                                    |
|                    T O W N                         |
|                                                    |
|                                                    |
|[<] Aurelia's city [>]            [Build]  [Leave]  |
+----------------------------------------------------+
```

Tapping an existing building opens its panel; tapping an empty plot opens *Build* with that building selected. Names of
buildings appear while the finger is down, and permanently as an option of the screen.

### 6.3 Build

```
+--------------------------+-------------------------+
| Build          [ ] all   |                         |
| [Barracks   ] available  |     the place, seen     |
| [Range      ] too dear   |     close up, with the  |
| [Stables    ] needs ...  |     building as a       |
| [Market     ] built      |     pale preview        |
|                          |                         |
| 1000 gold, 5 materials   |                         |
| [ Build ]       [ Close ]|                         |
+--------------------------+-------------------------+
```

Choosing a row glides the camera to its place. By default only what can be built now is listed; *all* shows the whole tree with
the reason why something is not available. HoMM V came to the same division: according to
[an article on its interface](https://www.maps4heroes.com/heroes5/town_construction_interface_eng.php), choosing buildings with the
camera alone was too slow in tests, and the final version put a plan of the city on one half of the screen and the selected
building on the other.

### 6.4 Panels of the buildings

Same division: panel on one half, building on the other. What is in them follows from the rules that are still to be written:
recruiting (`unit_*`), trading (`market`), laws (`law`), manpower (`manpower`), level and income (`main`).

---

## 7. What it needs from the rules

The screen shows the state and sends orders, like every other screen. It decides nothing.

| Needed | Today |
|---|---|
| A city has a faction | Only heroes have one |
| A city knows what is built in it | Not stored |
| Building definitions as data: id, place, cost, requirements, levels | None |
| An order to build, and an event when it happened | None |
| Recruiting, growth, armies | None |
| Opening a city without a hero there | A city opens only where a hero stands |

A new order also needs an entry in the codecs and in the test that a day that counts is the day its player saw (CLAUDE.md,
*Adventure map*).

**Open conflict: law research.** The strategic overview (pillar 4) says buildings and laws "never gate the same thing". A
building that *speeds up* or *cheapens* laws fits. If laws *require* it, the pillar has to change. See §10.

---

## 8. Technical frame

For whoever builds it; names are suggestions.

- `client/town/`, client only. One scene per faction, composed in the editor, with one **slot** node per place. A slot holds its
  id, the size of its tap box, its shot, and what is shown per state (plot, building, upgrade).
- **The game sees slots by id.** The scene is given what is built and shows it, at once when opened and with animation when
  it happens while open. A faction scene without one of the required slots fails a test.
- **Tapping:** the nearest tap box a ray meets, calculated, without physics, as on the adventure map. What you see is what you tap.
- **Entry:** `client/adventure/screens/defs/city.tres` already accepts a scene in place of its placeholder. Windows are small
  panels over a dimmed map today; the city needs a full-screen variant.
- **The map stays loaded** while the city is open (building it takes up to 1.6 s) but is neither drawn nor steered. The town's
  light must not mix with the map's.
- **Effects** (dust and light when something is built) are ordinary `VfxDef`s.

**Budget**, the same as the adventure map's: 200 draw calls, 250,000 triangles and 16.6 ms on the reference PC (Intel UHD 630,
1280×720). A sun with shadows draws everything twice, so the models may have about half:

| Part | Triangles | With shadows |
|---|---|---|
| 16 buildings, 4,000 each on average | 64,000 | 128,000 |
| Terraces, walls, small scenery | 30,000 | 60,000 |
| Figures, effects, backdrop | 20,000 | 40,000 |
| **Total** | **114,000** | **228,000** |

Textures at most 1024² per building, as for units. No figures for a phone exist yet for any part of the game.

---

## 9. Order of work

1. **Grey-block town.** All 16 places as boxes with the layout of §3.2, camera (§4), light, depth and fading HUD (§5, 1–4).
   A button on the debug panel opens it. Build buttons only switch boxes on and off; it is not connected to a match.
   *Question it answers: is it a pleasure to arrive here and to fly around, on a phone too?*
2. **Rules.** `control-nodes-and-cities.md` and `buildings.md`, then the state and the orders (§7).
3. **Connection.** The city opens from the map; *Build* builds.
4. **Empire models**, one at a time in place of their boxes: main building first, then terraces and walls, then the units'
   buildings. A town of boxes and models stays playable all the while.
5. **Life, sound, further factions.**

Step 1 is right when flights feel smooth and can always be interrupted, every place can be tapped at the largest UI size on a
phone screen, and the budget holds with all 16 places filled.

---

## 10. Open questions

- **Law research (§7):** does the building speed up laws, or do laws require it? (Proposed: it speeds them up; the pillar stays.)
- What do the five spare places become? Walls, a magic building and a faction's special building seem likely.
- How many levels does the main building have, and does each look different? (Proposed: three looks.)
- Is one building per day and city the limit, as in HoMM?
- Do the times and limits of §4 feel right? They can only be judged in the grey-block version.
- Should there be an option for less camera movement, for players who get motion sick? (Proposed: yes, glides become short fades.)
- Do control nodes get a small scene of their own? (Proposed: no, a panel is enough for 2–3 choices.)
