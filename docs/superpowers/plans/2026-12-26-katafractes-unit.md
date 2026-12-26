# Katafractes: a mounted lancer, playable in battle

## Context

`docs/factions/empire.md` lists **Katafractes** as the Empire's tier 5 unit, but it isn't in the game. There are three raw
models in `raw_assets/f0_empire/units/`: `t5_Katafractes_horse.glb` (rigged, 5 clips), `t5_Katafractes_human.glb` (static) and
`t5_Katafractes_weapon.glb` (a lance). Goal: one animated model of a rider with a lance on his horse, and a unit you can add
and play in the sandbox. It is the project's first mounted unit, so the build script should be reusable for the next one.

**Decided with you**
- Footprint 2x2.
- Death: the horse goes down on its side, the rider is thrown clear, lance in hand.
- Attack: couched lance, the horse gathers and surges, one strike.
- Rules: placeholder stats, basic melee attack, no ability; new tag Cavalry.

**No resources needed from you.** Optional, would improve the result later: a real horse death clip from Meshy (the only one is a
wolf's).

## Measured facts

| | Horse | Rider | Lance |
|---|---|---|---|
| Triangles | 3,000 | 4,000 | 296 |
| Size in file | 1.9 long, 1.6 tall | 1.9 tall, A-pose, faces the same way as the horse | 1.22 long, lies diagonally |
| Skeleton | 28 bones | none | none |
| Textures | 2048² colour + normal map | same | 2048² colour |

- Total 7,296 triangles; the budget for 2x2 is 24,000. No decimation needed.
- The horse has a modelled saddle: seat at y 0.0..0.25, between a raised front and back, over the bone `spine2`.
- The rider is one piece, his coat closed down to the knees. Lance: grip at 0.12–0.28 of 1.22, guard at 0.30–0.36, then the shaft.
- `wolf_dead` starts crouched below the ground, hops about 0.4 and ends about 0.2 above the ground.
- `ContactMeasurer` (`godot_files/tools/contact/contact_measurer.gd`) reads **one** skinned mesh, and `ModelFigure` one
  skeleton and one AnimationPlayer. So rider and horse become one mesh (two materials) on one skeleton.

## My calls (correct me if wrong)

- **Scale:** the rider keeps 1.9 m, like the Magi; the horse is enlarged about 1.37x. On the board the pair is about 1.7 high.
- **Rider's skeleton:** about 17 own bones (`rider_hips`, spine, head, arms, hands, thighs, shins, feet), `rider_hips` a child of the
  horse's `spine2`. No donor clip has a sitting pose, so every rider clip is scripted. Fingers are bent round the grip once and
  baked into the mesh; no finger bones in the game.
- **Coat:** split front and back between the legs, each half following its thigh; what ends up inside the horse is hidden.
- **Lance:** separate mesh on the right hand's bone (the project's rule for weapons), its own texture reduced to 512². Length
  2.2–2.6 m, chosen so that the step toward a 1x1 target goes forward, not back. Left hand held as if on the reins.
- **Normal maps are dropped**, as for the other units: invisible at board size, and they cost memory on Android.
- **Only used clips are exported:** `Idle_Mounted`, `Run_Mounted` (from `Running`), `Attack_Lance`, `Hit_Mounted`, `Death_Mounted`.
- **Stats:** hp 55, attack 22, defence 45, movement 8, speed 9, size 2, range 1. Tags `cavalry`, `human`.
- **The demo armies don't change** (as with Magi Synesis): you add him with the sandbox's add-unit control. A 2x2 unit in the demo
  scenario would also change every random map made from it.
- **Id and spelling** `katafractes`, as in your document and file names. Raw exports stay untouched.

## Files

| New | What |
|---|---|
| `raw_assets/f0_empire/units/t5_katafractes_build.py` | the one re-runnable build script |
| `raw_assets/f0_empire/units/t5_katafractes_mounted.{blend,glb}` | its output |
| `godot_files/assets/units/f0_empire/t5_katafractes/katafractes.glb` (+ textures, `.import`s) | game copy |
| `godot_files/data/units/f0_empire/t5_katafractes/katafractes.tres` | `UnitDef` |
| `godot_files/client/units/visuals/f0_empire/t5_katafractes/katafractes.tres` | `UnitVisualDef` |
| `docs/superpowers/plans/2026-12-26-katafractes-unit.md` | this plan, as for earlier units |

Changed: `godot_files/data/tags/tag_catalog.tres` (`cavalry`, category type), `docs/combat design/tags.md`,
`tests/client/units/test_unit_visual_data.gd`, `tests/sim/data/test_data_integrity.gd`, `docs/art/unit-models.md` (a *Mounted units*
section and an example), `docs/factions/empire.md` (the Katafractes entry).

## Steps

1. **Tests first.**
   - `test_unit_visual_data.gd`: add `katafractes` to `MODELLED_UNITS`; the lance is a mesh on a `BoneAttachment3D` of the right hand;
     the melee attack resolves to `Attack_Lance` with exactly one strike; the clips above exist.
   - `test_data_integrity.gd`: size 2, melee, has `cavalry` and `human`, not `infantry`, no abilities.
2. **Unit data and tag.** `UnitDef` in the Assassin's format, plus the `cavalry` `TagDef`.
3. **Build script, bodies.** Reuse from `t2_u1_magi_synesis_build.py` (`import_glb`, `update`, weight transfer and smoothing by region,
   finger bending) and `t4_assassin_build.py` (`solve_arm`, `rotate_about_head`, `capture_pose`, hemisphere-safe keys, export).
   - Scale, place joints, weight the rider (Blender's bone heat, limited by region so an arm never pulls the coat; fall back to
     the donor transfer from the Assassin if heat fails on this mesh).
   - Split the coat, seat him, close the hands, make the seated pose the rest pose, join with the horse, add the lance.
   - The script asserts: every vertex weighted, triangle count, seat within 3 cm of the saddle, both hands closed.
4. **Clips.** 24 fps, each starting and ending on the idle's first frame, except the run and the death.
   - *Idle:* `horse_Idle` with the rider breathing, lance raised and tilted forward.
   - *Run:* `Running`; the rider's back and arms absorb most of the horse's rise and fall, lance lowered.
   - *Attack (about 1.3 s):* gather back, lower and couch the lance, surge, one strike slightly downward (tip 0.3–1.2 m high on the
     board, tested), hold, recover. Feet stay planted: the board does the step.
   - *Hit (about 0.6 s):* starts at once: head and neck jerk up and back, the front sinks, the rider rocks back.
   - *Death (1–2 s, tested):* blend from the idle into `wolf_dead`, flatten the hop, settle the body on the ground; the rider slides
     off on the side away from the legs and comes to rest on the ground, within the unit's cells.
   - The script logs and limits: feet and body at most 3 cm below or above the ground, lance never through the horse's head or neck.
   - Look at each clip from two sides in small Blender renders (written to the scratchpad) before going on.
5. **Import and visual.** Copy the `.glb`, set the import options from `docs/art/unit-models.md` step 4, import. Write the visual, then
   fill `hurt_body` and the strike from `tools/measure_unit_contact.gd -- --unit=katafractes`, and set `lunge_in` / `lunge_out`.
   `ContactMeasurer` should need no change; if its 8 slices fit a horse with a rider badly, improve the measurer, not the numbers by hand.
6. **Docs.** The files listed above.

## Risks

- **The coat over the saddle** is the hardest part. If the split tears visibly, I widen the shared-weight band, then trim the hidden middle.
- **The wolf clip** may still look wrong on a horse after correction. Then I script the fall from the idle pose instead, and tell you.
- I could only read the models' shapes and colours as numbers so far; the first renders come in step 3. If they show something
  different (for example a lance meant to point the other way), I tell you before continuing.

## Verification

Import first (`--import`); then run independent checks side by side, each script about a minute at most.

- `test_unit_visual_data.gd`, `test_melee_contact.gd` (he hits every model and every melee unit hits him, 0–12 cm deep, straight and
  diagonal) and `test_data_integrity.gd`, each alone with `-gselect`.
- The whole GUT suite, split into parts that run at the same time and together cover every test file. I compare the number of
  tests run with the unsplit total, and look for `leaked at exit` in each part.
- Headless start with `--verbose --quit-after 120`: no errors or leak warnings.
- By eye: `tools/melee_preview.gd` captures with him as attacker (against `magi_noviate`, straight and `--offset` diagonal) and as target
  (of `assassin`), then in the sandbox: add him, deploy, move, attack, take a hit, die. Check size on the ring, facing, label
  height, and the frame at the strike.
- Re-running the build script gives the same triangle count, bones and clips.

I commit nothing unless you ask.
