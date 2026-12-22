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

## Example: Magi Noviate (`f0_empire/t2_magi_noviate`)

4,133 triangles, 21 bones, one 2048² texture (imported at 1024²). Clips: idle `Idle_12`, move `Running` ×1.5,
attack `Talk_with_Right_Hand_Open` 0–2.7 s ×2 (impact 0.22, the open-palm peak), hit `Hit_Reaction_1` ×1.5, death `Strangled_and_Fall_Forward` 3.3–7.8 s ×3 (≈ 1.5 s, ends face down).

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
