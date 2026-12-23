# Strategic map graphics: how the terrain is drawn, and why

Research for milestone 17. Each feature of the adventure map was built in two ways on a real map, looked at and
measured. This page keeps the results, so nobody has to repeat the comparison. What the map must look like is in
[world-map-view.md](<../strategic design/world-map-view.md>).

| Feature | Choice | Status |
|---|---|---|
| Ground | Blend the 4 nearest tiles by painted height | Chosen |
| Water | Drawn flat in the ground shader | Chosen |
| Mountains | Relief mesh only, with strong noise | Chosen |
| Props | One MultiMesh per prop and 32×32-tile chunk | Chosen |
| Shadows | Props and mountains, not the flat land; distance follows the camera | Chosen |

![The chosen techniques, close view](images/map-close.jpg)
![The same map from distance 61, just before the strategic view](images/map-far.jpg)

These are prototypes: the colours and the shapes of the props are still rough, and the mountains cast no shadow yet.

## How it was measured

- Map: template `four_corners`, seed 1 (128×128 tiles). 1280×720, vsync off, Intel UHD 630, Compatibility renderer.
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
- **Turning shadows off changes the colours**: the picture gets darker and greyer in this renderer. A "no shadows" setting
  for slow phones would need its own light values.
