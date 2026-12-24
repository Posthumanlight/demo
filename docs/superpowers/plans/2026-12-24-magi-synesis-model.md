# Magi Synesis: rigged model with a low-poly staff, playable in battle

## Context

`docs/factions/empire.md` lists **Magi Synesis** as an upgrade of the Magi Noviate, but she isn't in the game. There are
two raw exports: her body (`raw_assets/f0_empire/units/t2_u1_magi_synesis.glb`) and her staff
(`…_weapon.glb`). The body has no skeleton and no clips. The staff is too heavy for a prop. Goal: a 300–600 triangle
staff, a rigged and animated body made to hold it, the staff following her hand through a Godot `BoneAttachment3D`, and
a unit you can add and play in the sandbox.

**Decided with you**
- Rig and clips come from the Magi Noviate, with finger bones added and a new staff attack scripted.
- Attack: ranged staff cast, using the existing fireball.
- Scope: playable unit (model, visual, unit file with placeholder stats). The demo armies don't change.
- Idle: staff planted upright in the right hand; carried tilted while running.

**No resources needed from you.** Blender 5.3.1 and Godot 4.7.2 are already in `D:\army\core`.

## Measured facts

| | Body | Staff |
|---|---|---|
| Triangles | 4,396 | 1,204 (one watertight piece) |
| Texture | one 2048² | 2048² colour + 2048² normal map |
| Size in file | 1.0 tall, centred on the origin | 0.11 tall, origin at the foot |

- Scaled to 1.9 m, her surface is a median 3 cm from the Noviate's (max 12 cm), same A-pose and floor-length robe. So the
  Noviate's skeleton (21 bones), weights and clips should carry over with small joint moves.
- Her legs are only shin stubs below a closed robe, and the ornaments are about a dozen loose islands.
- Fingers are separate geometry. The Noviate's skeleton has no finger bones.
- The staff is almost entirely two flat colours: brass (245, 175, 32) and leather (117, 64, 26). The leather grip is at
  58–67% of its length, so a **1.7 m staff** standing on the ground puts the grip at her lowered hand (about 1.0 m).
- At that length the shaft is roughly 7 cm thick, too thick for her 9 cm wide hand.

## My calls (correct me if wrong)

- **Raw exports stay untouched** (project rule). The low-poly staff is a new file, not an overwrite.
- **Staff look:** two plain materials (brass, leather) like the Assassin's daggers, no textures. Saves a second texture and
  a normal map on Android, and almost nothing is lost, as the texture is flat colour.
- **Shaft slimmed** to about 4.5 cm so her fingers can close on it. The crown keeps its size.
- **Finger bones on the right hand only.** The left hand keeps its modelled relaxed pose. At most 36 bones in total.
- **Only used clips are exported:** idle, run, hit, death, attack.
- **Placeholder stats** over the Noviate: hp 15 (12), attack 7 (5), defence 15 (10), speed 8 (7). Range 5, movement 4 and
  tags are inherited. No abilities.
- **The fireball leaves from chest height**, as for every ranged unit (`EventAnimation.chest`). I pose the attack so the
  crown is there at the moment of the shot, instead of adding a "muzzle point" feature.

## Files

| New | What |
|---|---|
| `raw_assets/f0_empire/units/t2_u1_magi_synesis_build.py` | the one re-runnable build script |
| `raw_assets/f0_empire/units/t2_u1_magi_synesis_weapon_low.glb` | the low-poly staff alone |
| `raw_assets/f0_empire/units/t2_u1_magi_synesis_staff.{blend,glb}` | the finished rigged body + staff |
| `godot_files/assets/units/f0_empire/t2_magi_noviate/magi_synesis.glb` (+ extracted texture, `.import`s) | game copy |
| `godot_files/data/units/f0_empire/t2_magi_noviate/magi_synesis.tres` | `UnitDef`, `parent` = magi_noviate |
| `godot_files/client/units/visuals/f0_empire/t2_magi_noviate/magi_synesis.tres` | `UnitVisualDef` |

Changed: `tests/client/units/test_unit_visual_data.gd`, `tests/sim/data/test_data_integrity.gd`,
`docs/art/unit-models.md`, `docs/factions/empire.md`.

No game code changes. Reused as they are: `MeshyImportRules`, `ContentIndex`, `UnitVisualCatalog`, `ClipResolver`,
`AttackAnimation`, `tools/measure_unit_contact.gd`, and the sandbox's unit picker, which lists every unit file by itself.

## Steps

Before starting: copy this plan to `docs/superpowers/plans/2026-12-24-magi-synesis-model.md`. No commits: you commit.

### 1. Failing tests
- `test_unit_visual_data.gd`: add `magi_synesis` to `MODELLED_UNITS`. New test: her staff is a `MeshInstance3D` named
  `Staff` whose parent is a `BoneAttachment3D` on `hand.R`; it has 300–600 triangles; her ranged attack resolves to
  `Attack_Staff_Cast` with the `fireball` effect.
- `test_data_integrity.gd`: `magi_synesis` compiles, descends from `magi_noviate`, is ranged, and has the stats above.

### 2. Build script: staff
Follow `t4_assassin_build.py` (headless, all numbers at the top, logs what it measures).
- Import, weld, mark each face brass or leather by sampling the texture, then drop the textures.
- Scale to 1.7 m; straighten and slim the shaft, blending into the crown and the foot.
- Collapse-decimate to about 500 triangles, taking more from the shaft than from the crown's prongs. The script asserts
  300–600, a closed mesh, and height and crown width within 3% of the original's proportions.
- Origin at the grip centre, +Y toward the crown. Export `…_weapon_low.glb`.

### 3. Build script: rig
- Import the Noviate (skeleton, weights, clips) and Synesis; scale her to 1.9 m, feet on the ground, facing −Y in Blender.
- Move the joints to her shoulders, elbows, wrists, neck and ankles, keeping bone roll so the clips still read correctly.
- Transfer weights from the Noviate's surface by region, so the arms don't pick up robe weights and the robe doesn't pick up
  hand weights (both lie close together at hip height). Give each loose ornament the weights of the body under it. Max 4
  weights per vertex, normalised; assert that no vertex is unweighted.
- Add right-hand finger and thumb bones, weight the fingers to them, and close them on the shaft with one grip pose in every
  clip (same method as the daggers).
- Parent `Staff` to `hand.R` with parent type *Bone*. Godot's importer turns this into the `BoneAttachment3D`.

### 4. Build script: clips
Right arm solved with the Assassin script's two-bone IK (`solve_arm`, `point_bone`, `rotate_about_head`), copied into this
script; the Assassin's script stays as it is.

| Clip | Change |
|---|---|
| `Idle_12` | the hand is held at one fixed point, so the planted staff's foot doesn't slide while she breathes |
| `Running` | arm at her side, staff tilted, crown forward and up, clear of robe and ground |
| `Hit_Reaction_1` | arm follows the chest, staff lifts off with it |
| `Strangled_and_Fall_Forward` | the hand no longer goes to the throat; the staff ends lying on the ground beside her |
| `Attack_Staff_Cast` (new, about 1.2 s) | from idle: lift and draw back, thrust the crown forward (the shot), hold, return to idle's first frame |

The script logs, per clip, the staff's lowest point (no deeper than 2 cm below ground) and, at the shot, the crown's distance
from the fireball's start point (target: within 0.2 cells).

### 5. Import into Godot
Copy the `.glb`, run `--import`, set the import options from `docs/art/unit-models.md` step 4 (import script, extracted
texture capped at 1024² and VRAM-compressed), import again.

### 6. Unit file and visual
- Unit `.tres` in the shape of `data/units/demo/trooper/veteran_trooper.tres`: parent plus the differing stats.
- Visual starting from the Noviate's: height 1.3, same clip speeds and sections as a starting point, `impact` at the thrust,
  fireball, same tint. `hurt_body` pasted from `tools/measure_unit_contact.gd -- --unit=magi_synesis`.

### 7. Docs
- `unit-models.md`: a *Magi Synesis* example (numbers, clips) and a short section on rigging an unrigged export from a
  relative's skeleton.
- `empire.md`: her description, role, tags and paths, with stats marked as placeholder.

## Verification

1. **Look at the staff** before rigging: render original and low-poly side by side in Blender. If the prongs look broken,
   shift triangles from the shaft to the crown, still under 600.
2. **Look at the rig:** render every clip at several frames, front and side. Check the grip, the robe while running, the
   shoulders, ornaments staying on, and the staff not passing through her body or the ground.
3. **Tests:** `-gselect=test_unit_visual_data.gd`, `test_melee_contact.gd` (the Assassin's daggers must touch her body
   correctly), `test_data_integrity.gd`; then the full suite, checking the number of tests run and that there are no leak
   warnings, plus the headless boot check.
4. **In the game:** capture the battle sandbox with a Synesis stack added: idle next to a Noviate, running, casting (the
   fireball leaving at the crown), hit and death.

I'll show you the staff comparison and the in-game pictures at the end. Pose and size are numbers at the top of the build
script, so changes are a quick re-run.

**Main risk:** the Noviate's run and death clips bend the robe strongly, and Synesis's robe is cut a little differently. If it
tears or the shins poke through, I reduce the leg swing in those clips instead of adding cloth bones.
