# Display options

**Status:** Implemented (M18). Behaviour is covered by tests in `godot_files/tests/client/options/`,
`godot_files/tests/client/test_sandbox_options.gd` and `godot_files/tests/client/ui/test_hud_column.gd`. Not checked yet:
a real Android phone (there are no export presets).

The player chooses how large the game window and the UI are. The choices belong to the device: they are never sent
anywhere and change nothing in a match.

---

## 1. What the player can choose

The **Options** button (beside *Debug* on the battle screen, in the last row of the map preview) opens a panel over the
current screen. A choice applies and is saved as soon as it is pressed. *Close* or Esc closes the panel. The screen behind
it is dimmed and gets no taps, clicks or wheel; held pan keys still move its camera.

| Option | Choices | Where |
|---|---|---|
| Window | Windowed, Fullscreen | Windows |
| Window size | 1152×648 (the default), 1280×720, 1600×900, 1920×1080, 2560×1440, 3840×2160 | Windows, while windowed |
| UI size | Auto (the default), 75%, 100%, 125%, 150% | Everywhere; no 75% on phones, where buttons would be too small to hit |

- Only window sizes that fit the screen with the window's frame are offered. The window is centred.
- Fullscreen always has the monitor's own resolution: Godot does not change the monitor's mode.
- A window the player drags to another size stays as it is until they pick a size. Dragged sizes are not saved.
- A saved size that does not fit the screen in use is shown as the largest that does, and kept for the larger screen.
- There is no option for the resolution of the 3D scene, so phones have no choice between speed and sharpness yet.

## 2. UI size

All UI is laid out on a canvas of at least 1152×648 units that is stretched over the window, so at 100% the UI takes the
same share of every 16:9 screen. The UI size is a factor on top (`Window.content_scale_factor`): at 125% everything is
larger and fewer units fit. **Sizes in UI code are canvas units, not pixels**, and need no change for any UI size.

- **Limit.** The battle HUD needs 820 units of width: its two columns and the collapsed turn feed side by side. A size that
  leaves less is reduced, and the panel says so ("This window fits up to 140%."). 16:9 fits 140%, a 19.5:9 phone all sizes.
- **Auto** is 100% on a desktop. On a phone it makes a button of 52 units 48 dp tall (7.6 mm, Android's smallest touch
  target), from the screen's pixel density: about 145% on a 6.1" phone, 100% on a tablet. Never below 100% or above 150%.
- The size is worked out again whenever the window changes.
- Names, numbers and damage on the board are part of the 3D scene: they follow the camera's zoom, not the UI size.

## 3. In code

`godot_files/client/options/`:

| Class | Job |
|---|---|
| `DisplaySettings` | The choices as plain values; reading and writing them (a missing or bad value is its default); which window sizes fit |
| `UiScale` | Pure: the factor for a choice, the limit, the sizes on offer |
| `DisplayOptions` | The node that applies and saves the choices (`user://settings.cfg`, section `display`) and follows the window |
| `GameWindow` | The only code that moves the window; tests use `FakeGameWindow` instead |
| `OptionsPanel` | The panel; `OptionsPanel.open_over(scene)` |

- `Main` creates `DisplayOptions` under the root window at the start, so it outlives changes of scene.
  `DisplayOptions.in_tree(tree)` finds it, or creates it when a scene was started on its own.
- **It is not an autoload on purpose:** autoloads also run in the tests and the capture tools, where the player's choices
  must not count. The capture tools take `--ui=<percent>` instead.
- A new option is a value in `DisplaySettings`, a setter in `DisplayOptions` and a row in `OptionsPanel`.
- A HUD that needs more width than 820 units raises `UiScale.MIN_CANVAS_WIDTH` (`test_ui_scale.gd` checks the columns).
- Tests: `OptionsFixture` installs display options with their own file and window; call `restore` afterwards.
- Window sizes and fullscreen may not work in the editor's embedded game view: test them in a window of its own.
