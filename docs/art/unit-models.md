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
   - Melee attack clips also set where the weapon reaches and when the figure closes in (`MeleeLunge`). Otherwise
     the board does a generic bump: 35 % of the way in at `impact`, then straight back.
     - `reach` is how far the weapon tip gets in front of the model's origin at the strike, in model units (metres in
       Blender). The figure scales it. The board then steps the figure just far enough for the tip to sink 5 cm
       into the target's body, whether the target is orthogonal, diagonal or large. For several strikes, use the
       shortest one's reach. Build scripts should log it (see the Assassin's).
     - `lunge_in` / `lunge_out` are shares of the played span: when the figure steps in and when it steps back.
       Keep `lunge_in ≤ impact ≤ lunge_out`; the test checks this. Step in before the first strike extends (the
       step takes 0.14 s), and step back after the last one. At `impact` the melee VFX plays and playback moves on:
       the target's hit reaction and damage popup start while the attacker is still close, and the attacker steps
       back on its own at `lunge_out`.
6. **Run the checks**: `-gselect=test_unit_visual_data.gd` (import settings, budget, loops, every clip exists,
   core actions resolve), then the whole suite.
7. **Look at it** in the sandbox (`godot --path godot_files`): size on its ring, facing, idle, run, attack timing
   and the death pose. Tune only the visual `.tres` numbers.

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
  in place: the board steps the figure toward the target and back (`reach`, `lunge_in`, `lunge_out`, step 5).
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
The script logs each key's dagger `reach`: 0.986 for the right thrust, 1.135 for the left stab.
Clips: idle `Idle_5`, move `Running` ×1.2, attack `Attack_Dual_Stab` (impact 0.56, `reach` 0.98 (the shorter right
thrust, so both strikes connect), `lunge_in` 0.14 (the coil, in close before the f8 thrust), `lunge_out` 0.68 (after
the left stab's hold)), hit `Sword_Parry_Backward_4`,
death `dying_backwards` ×1.4 (≈ 1.55 s). Unused: `Walking`, `Sneaky_Walk`. `dying_backwards` carries root motion: the
body falls about ⅔ of a cell back from its spot. This is accepted, and nothing strips it.
