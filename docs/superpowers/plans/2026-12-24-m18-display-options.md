# M18: display options (window size, fullscreen, UI size)

## Context

The game has no options at all: it opens in a 1152×648 window, and the UI is always the same share of the screen. The
player should be able to choose the window size and the UI size, and the game should remember the choice. The change must
leave the existing screens, tests and capture tools working as they do now.

What the code does today, and why that makes this cheap:

- The project stretches the UI (`canvas_items` / `expand`) from a base of 1152×648. Every HUD size is written in those
  units, so Godot's `Window.content_scale_factor` resizes the whole UI at once, with **no edits to the HUD's sizes**.
- Taps, camera rays and tooltips already work in the same stretched units, so they should follow the factor by themselves
  (a test will prove it).
- [HudColumn](../../../godot_files/client/ui/hud_column.gd) refits when the viewport changes and scrolls when it is too tall.
  [TurnFeed](../../../godot_files/client/battle/hud/turn_feed.gd) scrolls sideways when it is too narrow.

## Decisions

| Question | Your choice |
|---|---|
| Resolution | Window only: windowed / fullscreen and window size. No 3D resolution option. |
| UI size default | Auto: 100% on desktop (as today), larger on phones from the screen's real size |
| Largest UI | 75–150%, limited to what fits the window; no layout redesign |
| Entry point | An Options button on the battle screen and on the world map preview |

## What the player sees

```
+------------------- Options -------------------+
| Window       [ Windowed ] [ Fullscreen ]      |
| Window size  [1152×648] [1280×720] [1600×900] |
| UI size      [Auto] [75%] [100%] [125%] [150%]|
|              This window fits up to 140%.     |
|                               [ Close ]       |
+-----------------------------------------------+
```

- A choice applies and is saved at once. The game behind is dimmed and takes no taps. Close or Esc closes the panel.
- Only window sizes that fit the current screen are listed (up to 3840×2160). The row is disabled in fullscreen.
- The line under UI size appears only when the chosen size had to be limited.
- On Android the two window rows are hidden, and 75% is not offered (buttons would be about 4 mm).

## Design

New folder `godot_files/client/options/`, client only. Nothing in `sim/` changes.

| New class | Job |
|---|---|
| `DisplaySettings` (RefCounted) | The choices: `fullscreen`, `window_size`, `ui_percent` (0 = Auto). Reads and writes a `ConfigFile`; a missing or broken value becomes its default. Also `window_sizes(room)`: which sizes fit. |
| `UiScale` (pure, static) | `factor(percent, window_px, base, dpi, is_mobile)` and `limit(window_px, base)` |
| `DisplayOptions` (Node under the root window) | Holds the live settings, applies them, saves to `user://settings.cfg`, and recalculates the UI factor whenever the window changes size. `DisplayOptions.in_tree(tree)` finds it or creates it. |
| `OptionsPanel` (CanvasLayer above the HUD) | The panel above. One helper builds every row of choice buttons, each at least `HudColumn.TOUCH_HEIGHT` tall, in `HudColumn.panel_style()`. |

Rules:

- **Limit:** the battle HUD needs 820 units of width: columns 290 + 250, four 12-unit margins, a collapsed turn feed of
  224, and a little slack. So `limit = unscaled canvas width / 820`: about 140% at 16:9. 150% fits on long phones.
- **Auto on phones:** make a 52-unit button 48 dp (7.6 mm): `48 × dpi / 160 ÷ (52 × stretch)`, kept between 100% and the
  smaller of 150% and the limit. That is about 145% on a 6.1" 2340×1080 phone and 100% on a tablet. An unknown dpi
  gives 100%.
- **Fullscreen** uses `MODE_EXCLUSIVE_FULLSCREEN`, which Godot recommends for games; the plain mode leaves a 1-pixel line.
- The window is resized and centred only when a window choice changes, so changing the UI size never undoes a window the
  player dragged. Dragged sizes are not saved. A saved size that no longer fits falls back to the largest that does.
- **Not an autoload.** Autoloads also run in GUT and in the `-s` capture tools, so a saved UI size would change test
  results and screenshots. [main.gd](../../../godot_files/client/main/main.gd) creates the node at boot instead. It must do so in
  the deferred call that changes the scene, because the root can't take children during `_ready`.
- **Buttons, not dropdowns or a slider:** a slider would move under the finger while the UI rescales.

Edits to existing code:

- [sandbox_hud.gd](../../../godot_files/client/battle/sandbox_hud.gd): the Debug toggle shares its row with an Options button, so
  the column gets no taller. New signal `options_requested`. The button is real UI, never marked debug.
- [map_preview_hud.gd](../../../godot_files/client/adventure/map_preview_hud.gd): an Options button in the last row, same signal.
- [battle_sandbox.gd](../../../godot_files/client/battle/battle_sandbox.gd) and
  [map_preview.gd](../../../godot_files/client/adventure/map_preview.gd): open the panel on that signal.
- [combat_ui_capture.gd](../../../godot_files/tools/combat_ui_capture.gd) and
  [map_preview_capture.gd](../../../godot_files/tools/map_preview_capture.gd): an optional `--ui=<percent>`.
- `project.godot` stays as it is. Changing the base size there would resize every HUD.

## Steps (test first, one commit each)

1. Branch `m18-display-options`; save this plan as `docs/superpowers/plans/2026-12-24-m18-display-options.md`.
2. **Check the engine first:** a small test that changing `content_scale_factor` emits the viewport's `size_changed` (the
   docs don't say) and that `HudColumn` refits. If it doesn't, `DisplayOptions` triggers the refit itself.
3. `UiScale` and `DisplaySettings` with tests.
4. `DisplayOptions` and the boot change, with tests that use their own settings file and restore the window afterwards.
5. `OptionsPanel`, then the button and wiring on both screens.
6. Layout tests at the largest UI size, and `--ui` in the capture tools.
7. Docs: new `docs/ui/display-options.md` with a row in `docs/README.md`; `combat-ui.md` §3 and §5.4; the preview section
   of `strategic-map-generation.md`; `CLAUDE.md` (the options folder, "sizes are canvas units", `--ui`).

## Verification

Run `--import` after adding the classes, then the full GUT run, the new test files alone with `-gselect` (leak check) and
the headless boot check. New tests cover:

- **UI size:** desktop Auto = 100%; the 6.1" phone ≈ 145%; tablet and unknown dpi = 100%; the 16:9 limit; the factor
  follows a window resize.
- **Settings:** they survive save and load; a broken file gives defaults; sizes too big for the screen are not offered.
- **Battle at the largest size:** the columns and the turn feed don't overlap, Generate can be scrolled to, and a tap on
  a unit's screen position still picks that unit's cell.
- **Panel:** fits the smallest canvas, buttons are touch-sized, taps don't reach the board, Esc closes it, and the window
  rows are hidden on mobile.
- **Existing test to change:** the preview's control count goes from 12 to 13. (Corrected while building: the headless test
  window is square, so `test_generate_is_reachable_on_a_short_viewport` does test a 648-unit screen and stays as it is.)

By hand on Windows: change size, go fullscreen and back, restart and see the choice kept, switch battle ↔ world map, and
look at captures at 75%, 100% and 150% for 1280×720 and 1560×720. Check the preview's two dropdown lists at 150%, because
popups are the part most likely to scale differently.

## Issues to know about

- **Android gets only the UI size.** With no 3D resolution option, weak phones have no speed setting. Fullscreen at 1080p
  also draws 2.25 times the pixels of the 1280×720 the world map was measured at (11.5 ms at its farthest 3D view on the
  UHD 630), so it may miss the 16.6 ms budget there. The options panel can take a 3D resolution row later.
- **Names and numbers on the board don't follow the UI size.** Unit labels and damage popups are 3D and scale with the
  camera zoom.
- **The editor's embedded Game tab may ignore window size and fullscreen.** Test those in a separate window.
- **Held WASD or arrow keys still pan the camera under the open panel.** Harmless, so left alone.

## Needed from you

1. **The Magi Synesis work on `main` is not committed.** Best to commit it before I start. The only file both changes
   touch is `CLAUDE.md`; if you'd rather wait, I'll commit only my own files and lines.
2. **An Android phone, export presets and the SDK** to confirm the Auto size on a real screen. None are set up, so until
   then I can only check it by calculation and with phone-shaped windows. This doesn't block the work.
3. **No art is needed.** The buttons use text, like the rest of the HUD.
