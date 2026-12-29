# Unit models: from Meshy to the battle board

How a unit gets its 3D model. Rules data (`data/units/`) never refers to models; the client maps them by unit id.

## Layout

Everything mirrors the unit's family folder (`docs/combat design/units-and-stats.md` §4.3):

| What | Where |
|------|-------|
| Meshy export (untouched archive) | `raw_assets/<faction>/units/<tier>_<family>.glb` |
| Rules data | `godot_files/data/units/<faction>/<family>/<id>.tres` |
| Model + extracted texture | `godot_files/assets/units/<faction>/<family>/<id>.glb`, `<id>_Image_0.png` |
| Visual (clips, height) | `godot_files/client/units/visuals/<faction>/<family>/<id>.tres` |

An upgrade without its own visual uses its base's model. A unit with no visual at all is a coloured block.

## Checklist for a new model

1. **Export from Meshy** with the rig (one skinned mesh) and the clips you need: at least an idle and a death;
   ideally move, attack (or cast) and hit. Save it untouched in `raw_assets/`.
2. **Check the budget.** At most **6000 triangles × size²** (a 1x1 unit: 6000). A texture larger than 1024² is
   fine in the file: the import caps it.
3. **Copy** it to `assets/units/<faction>/<family>/<id>.glb` and import once
   (`godot --headless --path godot_files --import`).
4. **Set the import options** in the `.glb.import` (or the editor's Advanced Import):
   - `import_script/path="res://tools/import/meshy_unit_import.gd"` (clips named `Idle*`, `Walk*`, `Run*`,
     `Running*`, `Casual_Walk*` loop, others play once; every material becomes single-sided)
   - `gltf/embedded_image_handling=1` (extract textures), `meshes/generate_lods=true`, `skins/use_named_skins=true`

   and in the extracted texture's `.png.import`: `compress/mode=2` (VRAM compressed),
   `process/size_limit=1024`, `mipmaps/generate=true`, `detect_3d/compress_to=0`. Import again.
5. **Create the visual** `client/units/visuals/<faction>/<family>/<id>.tres` (`UnitVisualDef`):
   - `unit_id`, `scene` (the `.glb`), `height` (1x1 infantry: 1.3), `yaw_degrees` (if the model doesn't face +Z),
     `vfx_tint` (colours tintable effects such as the default shot).
   - `vfx` (optional): action → effect, e.g. `attack_ranged` → `client/vfx/defs/fireball.tres`
     (docs/combat design/vfx.md). Without it the unit uses the default effects.
   - `clips`: action → `ClipSpec`. Actions: `idle`, `move`, `attack` (or `attack_melee` / `attack_ranged`),
     `cast`, `hit`, `death`, `revive`. `attack_melee`, `attack_ranged` and `cast` fall back to `attack`.
   - Per clip: `from_seconds` / `to_seconds` pick a section, `speed` scales it, `impact` (share of the played
     section) is when a hit lands or a projectile leaves: attacks and casts let playback move on from there while
     the clip finishes. `wait` (share of the section) only matters for death, which holds up playback.
     Aim for an attack of about 1–1.5 s and a death of about 1.5 s (tested: 1–2 s).
   - `hurt_body`: the body's hit shapes, a `HurtBody` of about seven capsules tied to bones. Weapons stop at these, so
     every model needs one (tested). Don't write it by hand: see *Melee contact* below.
   - A melee attack clip also has `strikes` (one `StrikeMark` per hit) and `lunge_in` / `lunge_out`: see *Melee contact*.
     `impact` isn't used then: the last strike is the impact.
6. **Run the checks**: `-gselect=test_unit_visual_data.gd` (import settings, budget, loops, every clip exists,
   core actions resolve, hit shapes and strikes match the model), `-gselect=test_melee_contact.gd` (every melee weapon
   ends 0–12 cm inside every model's real mesh), then the whole suite.
7. **Look at it** in the sandbox (`godot --path godot_files`): size on its ring, facing, idle, run, attack timing
   and the death pose. Tune only the visual `.tres` numbers.

8. **Render its picture** for armies and lists: `tools/unit_portraits.gd -- --unit=<id>` (windowed) saves
   `assets/ui/portraits/<id>.png`. Run `--import`, turn mipmaps on in its import settings and set `portrait` in the visual. A unit
   without a picture shows its initials; an upgrade without a visual of its own shows its base. A drawn picture (square PNG with
   transparency, 128 px) can replace the file as it is.

## Melee contact

The board steps a melee attacker so that its weapon just touches the target, whatever the weapon's length and the
target's size (`MeleeLunge`, `StrikeContact`). It needs two things from the visuals, both **measured from the model**:

- the attacker's `strikes`: for each hit of the clip, `at` (share of the played span) and the weapon's line at that moment
  (`base` = the hand end, `tip`), in model units;
- the target's `hurt_body`.

1. **Measure**: `godot --headless --path godot_files -s res://tools/measure_unit_contact.gd -- --unit=<id>
   [--action=attack] [--weapon-bone=<bone>]`. The visual must already have its `idle` and attack clips. It prints how far
   each weapon reaches over the clip, and the `hurt_body` and strike blocks to paste into the visual. Weapons on bone
   attachments are found by themselves; for a weapon that is part of the body's mesh, name the bone that holds it.
2. **Check the strikes.** They are a suggestion: the moments where a weapon's reach peaks. Remove the ones that aren't
   hits. A tip must be 0.3–1.2 m high on the board, so that every body is there to be hit: a big unit's clip has to strike
   down at infantry.
3. **Set the window**, in shares of the played span: `lunge_in` is when the figure starts its step, `lunge_out` when it
   steps back. Keep `lunge_in` < the first strike and the last strike ≤ `lunge_out` (tested). The step ends exactly at
   the first strike, so start it early enough to look like a step (0.15 s or more).
4. **Look at it**: `godot --path godot_files -s res://tools/melee_preview.gd -- --attacker=<id> --target=<id>
   [--offset=1,1] [--speed=0.25]`. `--capture=<dir>` saves a PNG at each strike instead.

Measure again whenever the model, a clip section or `yaw_degrees` changes: the test compares the strikes with the model.

What the board does with it: the target turns to its attacker; each strike gets its own step (back, for a weapon longer
than the gap) that sinks the tip 5 cm into the body; the melee effect plays at the contact point; every strike pushes the
target back a little, and at the last one its `hit` clip and the damage number start in the same frame. So the `hit` clip
should recoil at once: skip a slow start with `from_seconds`. A unit without strikes, or without a model, bumps the target
with its own front.

### Footwork: units whose feet must walk the step

The board moves the whole figure toward its target and back, 0 to about 1.4 m, depending on the target's size and side. An
infantryman's clip strides anyway and hides it; a standing horse visibly slides. Such a unit gets several attack clips, each with
footwork for its own step length:

- `clips` holds the shortest, `attack_steps` the others in order. Each `ClipSpec` says which `step` (board metres) its feet walk,
  and has its own `strikes`, `lunge_in` and `lunge_out`. `MeleeLunge.choose` plays the one nearest to the step the strike needs, so
  0.2–0.3 m between them is enough.
- The feet have to follow the board's own movement: `smoothstep` from `lunge_in` to the strike, still until `lunge_out`, `smoothstep`
  back to the clip's end. A foot on the ground moves backwards in the clip by as much as the board moves forward. `Footwork` in
  `raw_assets/f0_empire/units/t5_katafractes_build.py` does it for a horse.
- `test_katafractes_steps_instead_of_sliding` lets a standing hoof slide at most 0.1 m, against targets of every size and side.
- Look at it with `melee_preview.gd ... --capture=<dir> --times=0.3,0.45,0.6,0.9,1.2`.

## Editing a model in Blender (weapons, new clips)

When a Meshy export needs more than import settings (a held weapon, a clip Meshy doesn't have), edit it with a
**headless Blender script**, never by hand, so the edit can be re-run from the untouched export:

- Next to the raw export in `raw_assets/` keep `<tier>_<family>_build.py` (the script), its output `.blend`
  (to inspect) and the output `.glb`. The output `.glb` is what step 3 copies into `assets/`.
  Run: `blender --background --factory-startup --python <script> -- <raw.glb> <out.blend> <out.glb>`.
- **Weapons are separate meshes parented to a hand bone** (Blender parent type *Bone*), not skinned into the body.
  Godot's glTF importer turns them into `BoneAttachment3D` + `MeshInstance3D`, so the weapon follows the hand in
  every clip. Give them their own materials: Godot ignores glTF vertex colours under a material.
- A weapon held in every clip needs the fingers closed in every clip: the script overrides the finger bones'
  rotations in all actions with one grip pose.
- New clips start and end on the idle's first frame, so the switch to and from idle is seamless. Melee attacks stay
  in place: the board steps the figure toward the target and back (*Melee contact* above).
- The importer's `Icosphere` (its bone display shape) is not part of the model; delete it before exporting.

## Rigging an export that has no skeleton

A static Meshy body can take the skeleton, skin weights and clips of a unit it resembles (the *donor*: about the same
build, pose and clothes). `raw_assets/f0_empire/units/t2_u1_magi_synesis_build.py` does it for Magi Synesis from the Magi
Noviate; start from it for the next one.

1. Scale the body to the donor's height, feet on the ground.
2. Move the donor's joints into the body (`JOINTS`). Upper arms and forearms turn to point at their child's new place, so
   the clips give the arms the donor's directions; the other bones keep their direction.
3. Bend the donor's surface to the new joints and read each vertex's weights from the nearest point of it, **by region**:
   an arm reads only the same arm, hair no arm, robe no forearm or hand, a foot only a foot. Loose pieces (buckles,
   scrolls) take the weights of the body under them as a whole, so they stay rigid.
4. **Long clothes share weights with everything within a few centimetres** (`CLOTH_RADIUS`). Without it neighbouring
   pleats follow the other leg by a few percent more or less, and the hem tears into spikes when the unit runs.
5. For a held weapon add finger bones to that hand and close them around it (`FINGERS`, `hold_staff`).
6. Give the clips a path for the **weapon**, not for the arm: `StaffArm` finds the arm for it. A planted staff then stands
   still while the body breathes.
7. Check the clip's ground contact: the Noviate's death floats 5–19 cm above the ground, which shows as soon as a weapon
   lies next to the body (`settle` lowers it).

Two things to know about Blender: clips that aren't the current one are lost when a `.blend` is saved, unless they have a
fake user; and a Decimate modifier ruins turned shapes (shafts, mouldings), so rebuild those from their measured profile and
decimate only the rest.

## Mounted units

A rider and his mount are **one model**: one skeleton, one skinned mesh with a material each, one AnimationPlayer. The game reads
one of each (`ModelFigure`, `ContactMeasurer`). `raw_assets/f0_empire/units/t5_katafractes_build.py` builds one from a rigged
horse, a static rider and a weapon; start from it for the next one.

1. **Scale the mount to the rider**, who keeps the infantry's 1.9 m, and set the visual's `height` so that he is as big as they are
   (board metres per model metre as for infantry, about 0.685). A horse needs a 2x2 footprint.
2. **Rig the rider standing**: his own bones (`rider_*`), Blender's bone heat for the weights, then rules by region: arms and trunk
   never share weights, helmet, hands and boots are rigid, a skirt follows the thigh of its side but hangs from the hips at the back.
3. **Seat him**: hips on the saddle, feet in the stirrups by a two-bone solve, and make that the rest pose. Then hang `rider_hips` on the
   mount's bone under the saddle and join the meshes.
4. **Script his clips over the mount's own.** `Rig` holds a pose as one matrix per bone; `ride_on` puts him into any pose of the
   horse (his back absorbs most of its tilt, a `Ride` says where the lance is and how he leans), `shift_body` moves the horse's
   body over planted hooves for clips the export lacks (attack, hit).
5. **Give the free hand something to do.** A hand held out as if on the reins looks empty. `HAND_SPOTS` names places on the mount's
   skin; `rest_hand` lays the palm on one and it follows that skin through the clip. On a neck the palm goes on the side: flat on
   top, the wrist bends by 90 degrees. The horse's head is 0.3 m out of an upright rider's reach.
6. **Let the script check itself.** It fails when the lance goes through horse or rider, when a hand misses its place, when the
   rider's skin stretches more than 15 cm (blend arm and trunk over a few rows at the armpits), or when the lowest point leaves the ground by more than 3 cm. Edits of the raw mesh (closing the fingers) need a limit on
   every side: one without a lower limit also bent the boots, and only a render showed it.

## Example: Magi Noviate (`f0_empire/t2_magi_noviate`)

4,133 triangles, 21 bones, one 2048² texture (imported at 1024²). Clips: idle `Idle_12`, move `Running` ×1.5,
attack `Talk_with_Right_Hand_Open` 0–2.7 s ×2 (impact 0.22, the open-palm peak), hit `Hit_Reaction_1` ×1.5, death `Strangled_and_Fall_Forward` 3.3–7.8 s ×3 (≈ 1.5 s, ends face down).

## Example: Magi Synesis (`f0_empire/t2_magi_noviate`, upgrade of the Noviate)

4,396 triangles + a 560-triangle staff (the export's has 1,204; bone-parented to `hand.R`, materials `StaffBrass` and
`StaffLeather`, no textures), 35 bones: the Noviate's 21 and 14 for the right hand's fingers. One 2048² texture (imported at
1024²). Built by `raw_assets/f0_empire/units/t2_u1_magi_synesis_build.py` from `t2_u1_magi_synesis.glb` (a static mesh),
`t2_u1_magi_synesis_weapon.glb` and `t2_magi_noviate.glb` into `t2_u1_magi_synesis_staff.glb` (the copy in `assets/`); the
low-poly staff alone is `t2_u1_magi_synesis_weapon_low.glb`.
Clips: idle `Idle_12` (the staff planted), move `Running` ×1.5 (carried at her side), attack `Attack_Staff_Cast` (30 frames
at 24 fps = 1.25 s: draw back, thrust at frame 13, held to 18; impact 0.45, just after the thrust), hit `Hit_Reaction_1` ×1.5, death
`Strangled_and_Fall_Forward` 3.3–7.8 s ×3 (she sinks down holding on to the staff, which ends on the ground beside her).
A shot leaves from the middle of the figure (`EventAnimation.chest`), not from the staff, so the thrust brings the crown to
that place: the script measures the distance and fails above 0.2 cells. Check it again when `height` or the fireball's
`muzzle_forward` changes.

## Example: Assassin (`f0_empire/t4_assassin`)

4,330 triangles + two 66-triangle daggers (bone-parented to `mixamorig:LeftHand` / `RightHand`, materials
`DaggerSteel` and `DaggerGrip`), 52 bones with fingers, one 2048² texture (imported at 1024²). Built by
`raw_assets/f0_empire/units/t4_assassin_build.py` from `t4_assassin.glb` into `t4_assassin_daggers.glb` (the copy in
`assets/`): the grip in every clip, plus `Attack_Dual_Stab` (32 frames at 24 fps = 1.33 s, from and back to `Idle_5`
frame 0: coil, right cross-body thrust at frame 10, left stab at frame 18 = impact 0.56).
The script logs how far each dagger reaches at each key.
Clips: idle `Idle_5`, move `Running` ×1.2, attack `Attack_Dual_Stab` (strikes at 0.308, the right
thrust, reaching 0.97, and at 0.569, the left stab, reaching 1.13; `lunge_in` 0.14, the coil; `lunge_out` 0.68, after the
left stab's hold), hit `Sword_Parry_Backward_4` from 0.08 s ×1.5 (so that it recoils at once),
death `dying_backwards` ×1.4 (≈ 1.55 s). Unused: `Walking`, `Sneaky_Walk`. `dying_backwards` carries root motion: the
body falls about ⅔ of a cell back from its spot. This is accepted, and nothing strips it.

## Example: Katafractes (`f0_empire/t5_katafractes`)

The first mounted unit: 7,296 triangles (horse 3,000, rider 4,000, lance 296), 47 bones (28 of the horse, 19 of the rider), textures
1024² for horse and rider and 512² for the lance, no normal maps. Built by `t5_katafractes_build.py` from `t5_Katafractes_horse.glb`,
`_human.glb` and `_weapon.glb` into `t5_katafractes_mounted.glb` (the copy in `assets/`). The horse is enlarged 1.30 times. The lance
(2.2 m, its handle slimmed to 5 cm) is bone-parented to `rider_hand.R`; the right hand's fingers are closed in the mesh, without bones; the left
hand is half open and rests on the saddle's pommel (`HAND_SPOT` in the script; `"neck"` lays it on the horse's neck in the idle).
Clips, at 30 fps: idle `Idle_Mounted` (the horse's `horse_Idle`), move `Run_Mounted` (its `Running`), six attacks, `Attack_Lance` (a
stomp, for a step of 0.04) and `Attack_Lance_025` to `_135` (1.2–1.9 s; *Footwork* above): the forelegs rise as the horse gathers,
the hind legs push, the forelegs land with the thrust, which reaches 1.38, and it steps back in diagonal pairs; hit `Hit_Mounted` (0.6 s), death
`Death_Mounted` (1.5 s). The horse's only death clip was a wolf's (`wolf_dead`): the script blends into it from the idle, keeps it on the
ground and throws the rider off over the horse's back, lance in hand. The body stays in its cells; an outstretched hand and the lance's tip
reach a little past them. The build log prints each attack's `step`, `lunge_in`, strike and `lunge_out` (lines with `CLIP`): copy them into the
visual when they change.

## Heroes on the adventure map

A hero uses a unit model and a unit visual (`UnitVisualDef`): everything above holds, except that only the clips `idle` and `move`
are needed. `client/adventure/heroes/visuals/<hero id>.tres` names the visual and, optionally, a square portrait. Its `height` must be
1.3 (`WorldScale.HERO_HEIGHT`); a rider may be up to 1.8, then change the test's expectation for that hero.
