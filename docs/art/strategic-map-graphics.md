# Strategic map graphics: how the terrain is drawn, and why

How milestone 17 draws the adventure map, what it costs, and how to add to it. Before it was built, each feature was tried
in two ways on a real map, looked at and measured; this page keeps those results, so nobody has to repeat the comparison. What the map must look like is in
[world-map-view.md](<../strategic design/world-map-view.md>).

| Feature | Choice | Status |
|---|---|---|
| Ground | Blend the 4 nearest tiles by painted height | Chosen |
| Water | Drawn flat in the ground shader | Chosen |
| Mountains | Relief mesh only, with strong noise | Chosen |
| Props | One MultiMesh per prop and 32×32-tile chunk | Chosen |
| Shadows | Props and mountains, not the flat land; distance follows the camera | Chosen |

![From the closest zoom](images/map-close.jpg)
![Forest, mountains, coast and ruins](images/map-places.jpg)
![From distance 61, just before the strategic view: the regions are already tinted](images/map-far.jpg)
![The strategic view](images/map-strategic.jpg)

## What it costs

Largest template (`four_corners`, seed 1), 1280×720, vsync off, Intel UHD 630, without the preview's controls (they add 27
draw calls):

| View | Draw calls | Triangles | Frame time |
|---|---|---|---|
| Close (distance 18) | 90 | 114,000 | 9.0 ms |
| Farthest 3D view (61) | 154 | 211,000 | 12.1 ms |
| Strategic | 50 | 7,000 | 4.1 ms |
| **Budget, 3D / strategic** | 200 / 60 | 250,000 | 16.6 / 8 ms |

During a match (`tools/match_capture.gd`, same map and settings, camera distance 26, four heroes):

| View | Draw calls without / with the HUD | Triangles | Frame time |
|---|---|---|---|
| Start of a turn | 119 / 169 | 145,000 | 10.7 ms |
| Where most guards stand (11 in view) | 129 / 179 | 146,000 | 10.2 ms |
| The same from 39.5, the farthest with models | 179 / about 230 | 182,000 | 12.5 ms |
| A route of several days | 112 / 164 | 176,000 | 10.8 ms |
| Hero walking | 106 / 156 | 156,000 | 10.8 ms |
| Strategic | 58 / 108 | 8,000 | 5.3 ms |

A hero is an animated model of 5,000 triangles. In the strategic look it is a token of two draw calls, so more than one more hero
there is over the budget; then all tokens must become one MultiMesh.

**Guards** up close are models too (`GuardsView`), and a dozen may be in view. So they are cheaper than heroes: frozen in one
pose, without shadows, with coarser meshes (about 1,700 triangles each), and all rings of the map in one draw call. A first
version without these savings needed 256 draw calls (with the HUD) and 314,000 triangles in the worst place. Farther away all guards of the map
are one draw call of flat icons.

Building the view takes 0.8–1.6 s (budget 2 s), 30 ms of it for the 117 guards. Of a close frame, about 3 ms are fixed, 3 ms the ground, 1.5 ms the overlay
with grid and borders, and the rest shadows, objects and props. **A sun with shadows makes this renderer draw everything
twice**, so work in the ground shader counts double. Not measured yet: a phone.

## How the variants were compared

These are the prototypes' numbers, without objects.

- Map: template `four_corners`, seed 1 (120×120 tiles). 1280×720, vsync off, Intel UHD 630, Compatibility renderer.
- **Close**: camera distance 18, a spot with water, mountains, forest and road. **Far**: distance 61, the most the 3D look
  ever shows.
- Frame time is the median of 90 frames. Repeated runs differ by 1–2 ms, so **smaller differences mean nothing**. Draw
  calls and triangles are exact and include shadows.
- Budget: 16.6 ms, 200 draw calls, 250,000 triangles.

"Plan" is the plan's first choice in every row. The rows below it change one thing each. The last two rows combine the
choices, without and with mountains casting shadows.

| Variant | Close: calls / triangles / ms | Far: calls / triangles / ms |
|---|---|---|
| Plan | 60 / 249k / 9 | 123 / **458k** / 14–15 |
| Ground: 2 strongest tiles | 60 / 249k / 10 | 123 / **458k** / 14 |
| Water: flat | 58 / 235k / 11 | 118 / **407k** / 15 |
| Mountains: no peaks | 48 / 230k / 11 | 102 / **428k** / 16 |
| Props: one merged mesh per chunk | 26 / **295k** / 10–12 | 49 / **503k** / 14–15 |
| Chunks of 16 tiles | 98 / 138k / 8 | **254** / **277k** / 10 |
| Terrain casts no shadow | 52 / 172k / 8 | 108 / **288k** / 10 |
| No shadows at all | 23 / 89k / 6 | 52 / 142k / 7 |
| **Chosen**, mountains cast none | 28 / 122k / 9 | 81 / 245k / 11–12 |
| **Chosen**, mountains cast in full detail | 36 / 157k / 10 | 102 / **341k** / 12–14 |

Mountain shadows in full detail break the triangle budget, so the game draws them from a coarser mesh (see Shadows).

## Ground

![Blending 4 tiles and 2 tiles](images/map-ground-blend.jpg)

Every tile has one ground layer. The shader looks up the 4 nearest tiles, adds each layer's painted height to its weight
and mixes only what is close to the strongest, so stones stick out of the grass instead of fading. Noise moves the borders
off the grid. All layers are slices of one texture array, so the whole land is one material.

- **Only the 2 strongest** looks the same (under 1 % of the pixels differ) and is not faster. It needs extra code to pick
  the two, so it brings nothing.
- **Roads** are drawn as lines between road tiles, over the ground. They stay continuous on diagonals.
- **Textures** come from a script that paints thousands of overlapping brush dabs. This suits every layer but rock, which
  looked like fur. Rock is made of flat, chiselled planes with dark cracks instead.

Later: more variants per layer, seasonal sets.

## Water

![Flat water and a sunken bed with a surface](images/map-water.jpg)

Compare the shores, not the colours: both kinds can have any colour.

- **Sunken bed plus surface** has to stop exactly at the tile's edge, because walkable land is flat. The shore shows the
  grid: straight sides and square corners.
- **Flat, in the ground shader** takes the shore from the smoothed distance to land, so it is round and wobbles like the
  other borders. A dark bank and foam give the depth. No second mesh, shader or draw call, and tapping water needs no
  special case.
- The cost: no real depth. From the map's camera (55° and steeper) this is hard to see; boats or a lower camera would
  change that.

Later: flow direction on rivers, reflections of the sky colour.

## Mountains

![Peak props, plain relief and rugged relief](images/map-mountains.jpg)

- **Peak props** look out of place: their shape, texture and outline never match the slope they stand on. They also cost
  21 draw calls and 31,000 triangles in the far view.
- **The relief alone** is one mass, but with little noise it is a smooth hill.
- **The relief with strong noise** gives a ridge peaks and saddles for free. Two things make it read as rock: a texture of
  chiselled planes, and flat facets (the normal comes from the screen derivatives of the position, so no extra vertices
  are needed).
- Pyramids sculpted into the relief were tried too: hardly visible after the facets, and three times slower to calculate.

Later: snow caps by theme, single Meshy landmarks.

## Props

- **One MultiMesh per prop and chunk:** 123 draw calls in the far view, well inside the budget. The nodes for the
  whole map build in 0.6–1.0 s, plus about 1 s to calculate the relief.
- **One merged mesh per chunk:** 49 draw calls, but the same frame time, 1.5–2.7 times the build time and more triangles.
  It is the way out if a phone turns out to be limited by draw calls.
- **Chunks of 16 tiles** hide more of what is off screen, but break the draw-call budget.

Later: Meshy models (change the mesh, nothing else), wind in the vertex shader.

## Shadows

![Terrain casting shadows and not](images/map-terrain-shadow.jpg)

- **The flat land casts none.** Drawing all the land again for the shadow map cost 170,000 triangles and about 4 ms, and
  nobody sees the difference.
- **Mountains must cast**, or they seem to float. In full detail that costs 95,000 triangles in the far view, so their
  shadow comes from a mesh with half the points in each direction (a quarter of the triangles).
- **The shadow distance follows the camera** (1.6 × its distance). Up close this saves 33,000 triangles and makes the
  shadows sharper.
- **One shadow split** is enough. 2 or 4 splits cost 2–6 ms more and look the same from above.
- **The shadow picture has 2048 pixels a side** while a map is on screen, instead of the engine's 4096: it looks the same and
  saves 2–3 ms.
- **Turning shadows off changes the colours**: the picture gets darker and greyer in this renderer. A "no shadows" setting
  for slow phones would need its own light values.

## How to add things

Everything is data in `godot_files/client/adventure/`; rules files never mention looks.

**A terrain.** Its rules are `data/adventure/terrain/<id>.tres`. Give it a look in `world/world_style.tres`: the ground
layer, the shape (land, road, water or mountain) and the decoration rules (which prop, how often, how many, how high, and
whether the middle of the tile stays free). Walkable terrain gets props of at most 0.9. A test fails for a terrain without
a look.

**A ground layer.** Write a function with the layer's name in `raw_assets/world/build_ground.py`, put the name into
`LAYERS` there and at the same place in `world_style.tres`, and run the script (command in its header). There is room for
12 layers; the last slot is free. Colours should look a little too bright in the script: it darkens them for the map's
light.

**A prop.** Write a function in `raw_assets/world/build_props.py`, run it, and use the prop's name in a decoration rule.
A Meshy model works too: save it as `assets/world/props/<id>.glb` with one mesh, 1 unit high, standing on the ground around
the origin, at most 150 triangles, coloured by its vertices. At most 8 kinds of props: each one costs a draw call per chunk,
two with a shadow.

**A model for a map object.** Set `model` in the object's style in `map_marker_theme.tres`. It is scaled to the style's
`height`; its front is +Z and its feet stand at y = 0. Keep the style's sizes true to the model, because tapping goes by
them. The height rule (world-map-view.md §1) is tested for every style.

**A mark on the ground** (ring, disc, flat icon) is a `GroundMark` (`client/marks/`): two triangles and a shader. Never build a ring
from a ready-made torus mesh: the engine's default has 4,096 triangles.

**An icon.** Put a square PNG with transparency (128 px) into `assets/ui/icons/`, with mipmaps on in its import settings, and set it as
`icon` in the object's style. With `flat` on, the object is a disc lying on its tile instead of a block. The guards' crossed
swords are a placeholder from `raw_assets/ui/build_icons.py`; to replace them, replace `guard.png`.

**Pictures in windows and the HUD** are the same kind of file. Until there is one, a colour and a letter are shown.

| For | Set it in |
|---|---|
| A resource | `icon` of its pile's style (`pile_gold`, …) in `map_marker_theme.tres`; it is then also on the pile |
| Experience | `experience_icon` in `client/adventure/heroes/talent_icons.tres` |
| A talent | `icons` there, by talent id. One picture for `logistics_1` is enough for all that build on it |
| A unit | [unit-models.md](unit-models.md), step 8 |

**After any change** look at it with `tools/map_preview_capture.gd` and compare its numbers with the budget above.
