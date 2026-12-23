# Camera

**Status:** Implemented (zoom and pan on the battle screen; the adventure map uses the same rig). Sections marked *Future* are designed but not
active yet. Behaviour is covered by tests in `godot_files/tests/client/camera/` and
`godot_files/tests/client/test_sandbox_camera.gd`.

The camera lets the player look closer at the fight and move around the board. It is presentation only: it never
changes game state and plays no part in the simulation, replays or the server.

---

## 1. Controls

Every camera feature can be used by touch; the mouse and keys are desktop conveniences.

| Action | Touch | Mouse | Keys (rebindable actions) |
|--------|-------|-------|---------------------------|
| Zoom in / out | Pinch two fingers | Wheel (a touchpad pinch arrives as Ctrl+wheel) | `+` / `-`, keypad `+` / `-` (`camera_zoom_in` / `camera_zoom_out`) |
| Pan | Drag with two fingers | Drag with the right button held | WASD or arrow keys (`camera_pan_left/right/up/down`) |

- Pan keys are physical keys, so WASD sits in the same place on any keyboard layout. Zoom keys follow the
  printed key (`+` / `-` wherever the layout puts them). Bindings from the project settings win over the
  defaults. Holding a zoom key repeats it.
- HUD buttons never take keyboard focus, so the arrow keys only ever move the camera.
- One finger (or a left click) stays a **tap** on the board. When a second finger lands, any tap in progress is
  dropped, so a pinch never selects or orders anything, even if the first finger did not move.

## 2. Zoom

- Zoom runs from **fully out** (the whole board fits on screen, the camera looking down at 55°) to **fully in**
  (4 world units from the focus, a flatter 35° view that shows unit models from the side). The angle changes
  smoothly in between.
- Each wheel notch or key press is the same step (8% of the range). Distance changes exponentially, so every step
  feels the same, near or far.
- The wheel and the pinch zoom **toward the point under the cursor / between the fingers**: that point of the
  ground stays where it is on screen. The zoom keys zoom toward the screen centre.
- A board so small that it already fits from the nearest distance does not zoom.

## 3. Pan

- A two-finger drag moves the board with the fingers (the ground under them follows them). Pinching and dragging
  work together in one gesture.
- A right-button drag grabs the board the same way: the ground point under the cursor stays under it. It follows
  the cursor exactly, with no glide. A right click without moving does nothing; the left button stays for taps.
- Keyboard panning moves at the same speed on screen at any zoom (it is faster in world units when zoomed out).

## 4. Limits and motion

- The point the camera looks at cannot leave the board (plus one cell of margin), so the board can never be
  lost off-screen.
- Every battle starts fully zoomed out on the centre of the board, and so does a battle restarted on a newly
  generated map.
- The camera glides: inputs set where it should go and it eases there quickly, the same at any frame rate.
  The one exception is the right-button drag, which follows the cursor exactly.
- The camera never moves by itself during play (no following units).

## 5. Future

- *Future:* rotation (Q/E, a two-finger twist); the camera already has a heading, fixed for now.
- *Future:* one-finger / left-button drag panning, if playtests ask for it.
- *Future:* optionally glide to the active unit when it is off-screen.

The adventure map uses the same rig and controls with its own tuning:
[world-map-view.md](<../strategic design/world-map-view.md>) §2.
