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
6. **Run the checks**: `-gselect=test_unit_visual_data.gd` (import settings, budget, loops, every clip exists,
   core actions resolve), then the whole suite.
7. **Look at it** in the sandbox (`godot --path godot_files`): size on its ring, facing, idle, run, attack timing
   and the death pose. Tune only the visual `.tres` numbers.

## Example: Magi Noviate (`f0_empire/t2_magi_noviate`)

4,133 triangles, 21 bones, one 2048² texture (imported at 1024²). Clips: idle `Idle_12`, move `Running` ×1.5,
attack `Talk_with_Right_Hand_Open` 0–2.7 s ×2 (impact 0.22, the open-palm peak), hit `Hit_Reaction_1` ×1.5, death `Strangled_and_Fall_Forward` 3.3–7.8 s ×3 (≈ 1.5 s, ends face down).
