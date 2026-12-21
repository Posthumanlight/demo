# Melee attacks that connect: a synced, reach-aware lunge

## Context

The Assassin's daggers never touch the target, whether it's another Assassin or the Magi Noviate. I measured why in
Blender and the GLB, with the figure scaled ×0.743 (1.75 m model → 1.3 m) and a 1.0 m cell:

| Moment | Clip time | Dagger tip from attacker centre | Attacker |
|---|---|---|---|
| Right thrust | f8–13 (0.33–0.54 s) | 0.73 m | at home: the lunge hasn't started |
| Left stab | f17–22 (0.71–0.92 s) | 0.84 m | the lunge runs 0.75→0.89 s and peaks at f21, the last frame of the hold |

The target's body surface is 0.81–0.89 m away orthogonally and 1.23–1.30 m diagonally.

**Cause 1.** The clip is authored in place, aimed at a chest 0.58 m away on the board. That is closer than any
neighbour, so a figure standing still can't reach.

**Cause 2.** `AttackAnimation._lunge` is a fixed bump. It moves 35% of the centre distance in 0.14 s and starts
*at* `impact`. That suits a block, not a clip with two strikes. The first thrust gets no step-in at all, and the
body only slides in after the left stab has already peaked.

**Fix (user's choice):** a generic melee lunge that is synced to the clip and aware of reach.
- The visual's attack `ClipSpec` declares when to step in, when to step back, and how far its weapon reaches.
- The lunge then closes exactly the gap between that reach and the target's body. This works for orthogonal and
  diagonal neighbours and for targets of any size.
- Units without these fields (block figures, demo units) keep today's bump, unchanged.

**Conventions:** at execution start, copy this plan to `docs/superpowers/plans/2026-12-21-melee-lunge.md`. Use TDD.
Don't commit: the user commits.

## Design

- **`ClipSpec`** (`client/units/clip_spec.gd`), three new exports:
  - `reach: float = 0.0` is the weapon tip's distance from the model origin at the strike, in **model units** (the
    number measured in Blender). 0 means unknown, which gives the generic bump.
  - `lunge_in: float = -1.0` and `lunge_out: float = -1.0` are shares of the played span: when the step-in starts and
    when the step back starts. −1 means generic.

  Because `reach` is in model units, the figure's own scale converts it, and changing `height` needs no retune.
- **`FigureTiming`** (`client/units/figure_timing.gd`) gains `reach` (board metres, 0 = unknown) and `lunge_in` /
  `lunge_out` (seconds from now, −1 = none), plus `has_lunge_window()`. The constructor is unchanged, and
  `none()` still means nothing played.
- **`UnitFigure.body_radius() -> float`** (abstract, `push_error` like `top_height`): the body's horizontal radius on
  the board.
  - `BlockFigure`: half its box width (`size × CELL_SIZE × 0.35`).
  - `ModelFigure`: half the smaller horizontal side (x or z) of the body bounds × its scale.
  - Test double `FakeFigure`: 0.2.
- **`ModelFigure`** (`client/units/model_figure.gd`):
  - DRY: one `_measure_body(model) -> AABB` replaces `_measure_height`. It skips meshes under a `BoneAttachment3D`,
    so weapons and props never widen or heighten the body. Height and radius both come from it. The Magi has no
    attachments, so its height doesn't change.
  - Store the scale factor.
  - `play()` fills in the new `FigureTiming` fields: `reach × scale`, and `seconds × lunge_in` / `lunge_out` when the
    share is ≥ 0.
- **New `MeleeLunge`** (`client/units/animations/melee_lunge.gd`, `RefCounted`) holds pure math and the schedule:
  - Fields: `step_in_at`, `strike_at`, `step_out_at` (seconds from the attack start) and `peak: Vector3`.
  - `static plan(timing, home, target_pos, target_radius) -> MeleeLunge`. Construct it with bare `new()`
    (CLAUDE.md leak traps).
  - `static advance(distance, reach, target_radius) -> float`:
    - reach ≤ 0: `distance × LUNGE_SHARE` (today's bump);
    - otherwise: `clampf(distance − target_radius − reach + BITE, 0, distance × MAX_SHARE)`.
  - The schedule:

    | | `step_in_at` | `strike_at` | `step_out_at` |
    |---|---|---|---|
    | Generic | `impact` | `impact + LUNGE_SECONDS` | right after the strike |
    | Synced | `lunge_in` | `impact` | `max(lunge_out, strike)` |

    The generic row reproduces today's behaviour exactly.
  - Constants live only here: `LUNGE_SECONDS 0.14` and `LUNGE_SHARE 0.35` move from `AttackAnimation`;
    `BITE 0.05` is how far the blade sinks in; `MAX_SHARE 0.6` keeps figures from overlapping.
- **`AttackAnimation`** (`client/units/animations/attack_animation.gd`):
  - Ranged is unchanged.
  - Melee waits until the impact time only for ranged; melee runs `_melee(attacker, target, timing, effect, tint)`
    from the start:
    1. Build the plan with the target's `figure().body_radius()`.
    2. Wait `step_in_at`, then tween to `peak` over `LUNGE_SECONDS`.
    3. Wait until `strike_at`. Play the impact VFX there, at the target's chest, awaited as today.
    4. Wait until `step_out_at`, then tween home.
  - Elapsed time is tracked, so an effect's hold is counted.
  - Playback still moves on once the attacker is home, as today.

**Assassin data** (`client/units/visuals/f0_empire/t4_assassin/assassin.tres`, attack spec): `reach = 0.98` (the
right thrust's tip, the shorter strike, so both strikes connect), `lunge_in = 0.14` (the coil, f4.5, so the step-in is
done by f8), `impact = 0.56` (unchanged), `lunge_out = 0.68` (f21.8, after the left stab's hold).

Results on the board:

| Target | Advance | Right thrust | Left stab |
|---|---|---|---|
| Assassin, orthogonal | 0.174 m | 0.05 into the body | 0.17 in |
| Assassin, diagonal | 0.588 m (under the 0.85 cap) | connects | connects |
| Magi, orthogonal (radius 0.19) | 0.13 m | connects | connects |

**Out of scope (follow-ups):**
- Equalising the two thrusts' reach in `t4_assassin_build.py`.
- Moving playback on at the strike, so the hit reaction plays during the attacker's step back.

## Tasks (TDD)

1. **`MeleeLunge`.** New test `tests/client/units/animations/test_melee_lunge.gd`:
   - reach 0 gives a 35% advance and today's schedule;
   - the orthogonal and diagonal reach-aware numbers;
   - the clamp at 0 when the reach is already enough, and at `MAX_SHARE`;
   - a synced window gives `step_in = lunge_in`, `strike = impact`, `step_out = max(lunge_out, strike)`;
   - `peak` lies on the home→target line.

   Then implement it, and point `AttackAnimation` at its constants.
2. **`ClipSpec`, `FigureTiming`, figures.**
   - Tests: in `test_model_figure.gd`, the timing carries the scaled reach and the window in seconds; a mesh under a
     `BoneAttachment3D` changes neither height nor `body_radius` (build it on `FakeModel.build`); defaults give no
     window and reach 0. In `test_block_figure.gd`, `body_radius = size × 0.35`.
   - Implement. Add `FakeFigure.body_radius()`.
3. **`AttackAnimation`.** Tests in `test_unit_event_animations.gd`:
   - the existing generic melee tests stay green (home, impact VFX at the target's chest);
   - new: with a FakeFigure timing that has a window and a reach, the attacker stands at `MeleeLunge.plan(...).peak`
     mid-window and is home at the end;
   - new: the impact VFX spawns at the strike time;
   - new: a target farther than the reach gets a larger advance (diagonal).

   Then implement `_melee`.
4. **Data rule and Assassin data.** In `test_unit_visual_data.gd`, every spec with a window has `lunge_in` and
   `lunge_out` both set, `0 ≤ lunge_in ≤ impact ≤ lunge_out ≤ 1`, and `reach ≥ 0`. Also assert the Assassin's attack
   has `reach > 0` and a window. Then edit `assassin.tres`.
5. **Tooling (optional, small).** `raw_assets/f0_empire/units/t4_assassin_build.py` logs each strike key's tip
   distance (`reach`) in model units. Then the number in the `.tres` is measured, not guessed: the right thrust
   should show ≈ 0.98 and the left ≈ 1.13.
6. **Docs.**
   - `docs/art/unit-models.md`, step 5: the new fields, and how to measure `reach`. Replace the "melee attacks stay
     in place" bullet: clips stay in place, and the board steps the figure in and out over `lunge_in` / `lunge_out`.
     Update the Assassin example with the new numbers.
   - `docs/combat design/vfx.md` §"Melee attack": the impact plays at the strike (`impact`) when the clip declares a
     window, otherwise at the lunge peak.
   - `CLAUDE.md`, the unit-visuals bullet: the ClipSpec fields gain `reach` / `lunge_in` / `lunge_out`, figures gain
     `body_radius`, and the lunge lives in `MeleeLunge`.

## Verification

- `godot --headless --path godot_files --import` (new `class_name`). Then run each touched test file with `-gselect`:
  `test_melee_lunge.gd`, `test_model_figure.gd`, `test_block_figure.gd`, `test_unit_event_animations.gd`,
  `test_unit_visual_data.gd`, `test_clip_spec.gd`. Then the full suite: check the count that ran, and that nothing
  leaked. Then `--verbose --quit-after 120`.
- In the windowed sandbox (`godot --path godot_files`), attack with the Assassin:
  - an adjacent Assassin orthogonally, then diagonally;
  - the Magi;
  - a 2x2 walker.

  Both daggers should enter the body. The figure should step in at the coil and back after the left stab. Block-figure
  melee units should look exactly as before. Tune only `reach` / `lunge_in` / `lunge_out` in the visual `.tres`.
  Optional screenshots: `tools/combat_ui_capture.gd`.
- Known unrelated failure: `test_the_magi_noviate_is_in_the_sandbox` (the working tree's Magi range is 5).
