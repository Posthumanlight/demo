# Melee contact: planned strikes + hit shapes

## Context

Melee units with different weapon sizes must reach targets of different sizes, touch them with little or no clipping,
and the target must react on the frame the weapon lands. The current `MeleeLunge` doesn't manage this. Measured on the
shipped models (posed at the strike frames, 8 target facings; negative = stops short):

| Blade depth in the target | Assassin → Assassin | Assassin → Magi |
|---|---|---|
| 1st thrust | −4 … +3 cm | −7 … +10 cm |
| 2nd thrust | +2 … +32 cm (one facing: passes beside the body) | +1 … +18 cm |

Causes:
1. A clip has one `reach`, but the Assassin's two thrusts reach 0.73 m and 0.84 m.
2. The target never turns, and its body is a circle sized from the T-pose.
3. The step is clamped at 0, so a weapon longer than the gap goes through the target.
4. Only the last strike gets a reaction. The Assassin's `hit` clip recoils ~8 cm, peaking ~0.3 s late, and snaps in with
   no blend. Block figures don't react.
5. The schedule chains separate timers, so the strike can land up to ~3 frames late (read from the code, not measured).

**User's decisions:** contact-driven strikes **plus** hit shapes for the exact contact point; the defender turns to face
its attacker.

**Prototype (in memory, real models):** 7–8 capsules per body, fitted from horizontal slices of the idle pose, with the
blade advanced until it touches. Five weapon profiles (both thrusts, a 1.15 m spear, a low and a high strike) ×
2 targets × orthogonal/diagonal: every depth was between −0.3 and +9.5 cm with a 4 cm bite. (Fitting per bone failed on
the Magi's robe: use slices.)

**Conventions:** at the start, copy this plan to `docs/superpowers/plans/2026-12-22-melee-contact.md`. TDD. Don't commit:
the user commits. Client only; the sim is untouched.

## Design

**Hit shapes are plain capsule data, not `Area3D`/Jolt.** Contact is computed with
`Geometry3D.get_closest_points_between_segments` at the strike itself. This has no physics-tick lag, no collision layers,
and can be tested headless.

### Data (`client/units/contact/`)
- **`StrikeMark`** (Resource): one strike of a clip. `at` (share of the played span), `base` and `tip` (the weapon's line
  at that moment, model units). This is the weapon's hit shape.
- **`HurtBody`** (Resource): the body's capsules as packed arrays `bones`, `from`, `to` (bone space), `radii`.
- `ClipSpec`: `strikes: Array[StrikeMark]` replaces `reach`. When it is set, the last strike is the impact and `impact` is
  not used. `lunge_in` / `lunge_out` stay.
- `UnitVisualDef`: `hurt_body: HurtBody` (null = one capsule from the mesh bounds, as today).

### Pure math
- **`HitVolume`** (RefCounted, board metres, figure space): capsules, with `gap(base, tip)`, `touch_point(base, tip)`,
  `front_at(height)`.
- **`StrikeContact`** (static), attacker at the origin facing +Z, target at `distance` facing it:
  - `step(strike, volume, distance)`: start at `−MAX_STEP_BACK` (0.35 m) and move forward by the remaining gap until it
    touches (≤ ~6 iterations in the prototype), then add `BITE` (0.05 m). Negative = step back (long weapons). If the line
    misses the body, use the closest approach, so there is always a step and a reaction.
  - `point(strike, volume, distance, step)`: where the weapon meets the surface.
- **`MeleeLunge`** (rewritten, still pure): keyframes `(time, offset toward the target)` with easing, `offset_at(seconds)`,
  `strike_times`, `duration`:
  `lunge_in → 0`, each strike's time → its own step (so the step **ends exactly at the strike**), hold to `lunge_out`,
  home by the end of the clip (at least `LUNGE_SECONDS`).
  - No strikes (blocks, unmapped models): one generic strike whose tip is the attacker's own front at 0.6 × its height.
    It uses the same formula, and the step takes `max(LUNGE_SECONDS, step / LUNGE_SPEED)`. `LUNGE_SHARE` / `MAX_SHARE` go.

### Figures and views
- `FigureTiming`: `strikes` (seconds; base/tip in board metres) replaces `reach`.
- `UnitFigure.hit_volume()` replaces `body_radius()`. `ModelFigure` builds it from `hurt_body` and the live
  `Skeleton3D` pose; `BlockFigure` and `FakeFigure` return one capsule.
- `ModelFigure` blends between clips (`BLEND_SECONDS` 0.08) instead of snapping.
- `UnitView`: `set_lunge(offset)` and `knock(direction)` move **only the figure** (their sum); `turn_to(point)` eases the
  yaw in 0.12 s. The view, ring and label stay on the cell, so there is no "home" to restore and no conflict with later
  move animations. A new lunge replaces a running one.

### Playback
- **`AttackAnimation._melee`**: the attacker faces the target, the target `turn_to`s the attacker, the clip plays, and
  **one loop** over `process_frame` (one clock, the same delta as the `AnimationPlayer`) sets the lunge offset. At each
  strike:
  - the contact point is recomputed from the target's live pose and the melee effect plays there (not awaited);
  - earlier strikes also `knock` the target;
  - at the last strike the method returns, so `DamageAnimation` plays in the same frame. The rest of the lunge runs on
    its own and stops if the view or stage is gone.
- **`DamageAnimation`**: besides the `hit` clip and popup, knocks the target away from the source's view if there is one
  (ranged hits too). `knock` = 0.10 m / size, out in 0.05 s, back in 0.2 s. It starts on the contact frame and works for
  blocks.
- **Default melee effect** `melee_hit` (impact only, small neutral sparks), so the contact point is visible. It goes in
  `BattleVfxDefaults.attack[attack_melee]`, within the VFX budget. A unit's own effect still wins.

### Authoring
- **`tools/contact/contact_measurer.gd`** (`ContactMeasurer`, testable): poses a visual's model
  (`bake_mesh_from_current_skeleton_pose` + bone-attached meshes) and measures
  - the weapon line per frame; suggested strikes = where its forward reach peaks;
  - the `HurtBody`: 8 height slices of the idle pose, front/back surfaces → one sideways capsule per slice, tied to the
    slice's dominant bone, arms and hands excluded by bone name (overridable).
- **`tools/measure_unit_contact.gd`** (CLI): `-- --unit=assassin [--weapon-bone=<bone>]` prints the reach table and the
  `.tres` blocks to paste. `--weapon-bone` is for Meshy models with the weapon baked into the body.
- **`tools/melee_preview.gd`** (windowed, like `vfx_preview.gd`):
  `-- --attacker=assassin --target=magi_noviate --offset=1,1 [--capture=<dir>]` loops the real attack side-on, or saves a
  PNG at each strike.

## Tasks (TDD; run `--import` after each new `class_name`)

0. Copy the plan and record the full-suite baseline. Check that `bake_mesh_from_current_skeleton_pose` works headless; if
   not, skin on the CPU in the measurer (the prototype's math).
1. **`HitVolume`, `StrikeContact`** + tests: orthogonal, diagonal, 2x2 target, spear steps back, miss → closest approach,
   contact point on the surface.
2. **Data and figures**: `StrikeMark`, `HurtBody`, `ClipSpec`, `UnitVisualDef`, `FigureTiming`, `hit_volume()` in all
   figures, blending. Tests: strikes scaled and in seconds, the volume follows a moved bone, the bounds fallback.
3. **`UnitView`** lunge / knock / turn + tests (the ring and label don't move; both offsets add up and return to zero).
4. **`MeleeLunge` + `AttackAnimation`**: rewrite `test_melee_lunge.gd` and the melee part of
   `test_unit_event_animations.gd`: offset at each strike time = its step, one effect per strike, playback resumes at the
   last strike, an attacker removed mid-lunge doesn't hang playback, a moved attacker keeps its new cell.
5. **`DamageAnimation`** knock + tests (away from the source; no source = clip only; blocks react).
6. **Measurer and CLI**, then fill in `assassin.tres` (two strikes near 0.31 and 0.56, `hurt_body`) and
   `magi_noviate.tres` (`hurt_body`). Trim the Assassin's `hit` clip (`from_seconds` / `speed`) so its recoil peaks within
   ~0.15 s.
7. **Content rules** in `test_unit_visual_data.gd`: every visual has a `hurt_body` with existing bones; every
   `attack_range` 1 unit has strikes; `lunge_in` < strikes in order ≤ `lunge_out`; tips 0.3–1.2 m high on the board (big
   units must strike down to infantry); stored strikes match a fresh measurement within 2 cm.
   **New `tests/client/units/test_melee_contact.gd`**: every melee visual × every visual × orthogonal/diagonal, blade depth
   against the **real posed mesh** is 0–12 cm at every strike. New units are covered automatically.
8. **`melee_hit`** piece and def, the defaults entry, and `test_battle_vfx.gd` (the shipped melee default is no longer null).
9. **`melee_preview.gd`**; tune `BITE`, knock and blend by eye.
10. **Docs**: `docs/art/unit-models.md` (step 5, both examples), `docs/combat design/vfx.md` §3, `CLAUDE.md` (unit visuals
    bullet, commands), and the `reach` comment in `raw_assets/f0_empire/units/t4_assassin_build.py`.

## Files

- **New:** `client/units/contact/{strike_mark,hurt_body,hit_volume,strike_contact}.gd`,
  `client/vfx/defs/melee_hit.tres`, `client/vfx/pieces/melee_hit/melee_hit_burst.tscn`,
  `tools/contact/contact_measurer.gd`, `tools/measure_unit_contact.gd`, `tools/melee_preview.gd`, and their tests.
- **Changed:** `client/units/{clip_spec,figure_timing,unit_figure,model_figure,block_figure,unit_view,unit_visual_def}.gd`,
  `client/units/animations/{melee_lunge,attack_animation,damage_animation}.gd`, `client/battle/units_view.gd` (a
  next-frame helper), `client/units/vfx/battle_vfx_defaults.tres`, both unit visuals, `tests/helpers/fake_figure.gd`.
- **Reused:** `VfxPlayer.play_once`, `BattleVfx.attack_vfx`, `UnitVisualCatalog`, `ContentIndex`, `FakeModel`,
  `VfxFixtures`, `BattleBuilder`, `battle_lighting.tscn`.

## Not in this change

- Hit-stop (a short freeze on contact), and a run-up for very long steps (an infantry unit at the corner of a 3x3 target
  steps over 1 m).
- Different attack clips by target height (HoMM3 has up/front/down attacks). The strike-height rule covers it until there
  is a large melee model.
- Equalising the two thrusts in Blender: each strike now has its own step.

## Verification

- `--import`, then each touched test file with `-gselect`, then the full suite: compare the count with the baseline and
  check for leaks. Then `--verbose --quit-after 120`.
- `test_melee_contact.gd` prints the depth per pair. Compare with the table above.
- `melee_preview.gd --capture` for Assassin → Assassin, → Magi and → walker (2x2), at offsets `1,0` and `1,1`: the blade
  touches the body, with sparks at the tip and the recoil starting on that frame.
- In the sandbox (`godot --path godot_files`): attack with the Assassin and with a walker (block). The defender turns, both
  thrusts land, the ring and label stay on the cell, and a killing blow still plays the death.
