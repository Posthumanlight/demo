# Assassin unit (Empire, tier 4)

## Context

The Empire faction (`docs/factions/empire.md`) lists *Assasins* at tier 4 with no data yet. The model work is already
done outside the game: `raw_assets/f0_empire/units/t4_assasin_build.py` turns the Meshy export `t4_assasin.glb` into
`t4_assasin_daggers.glb`. That build adds bone-parented daggers, a grip in every clip and the `Attack_Dual_Stab` clip.
This plan brings the Assassin into the game as a **plain melee stat block with no abilities**. Backstab was dropped
because the sim has no facing (combat-map.md §4).

**Decisions (from Q&A):**
- Id `assassin`, family folder `t4_assassin`. The misspelled raw files are renamed to `assassin` (they are untracked,
  so a plain `mv` is enough).
- Stats: hp 30, attack 15, defence 30, attack_range 1 (melee), movement 6, speed 10, crit_chance 25,
  crit_multiplier 175, no armour penetration. Tags `infantry`, `human`; movement mode `ground`; 1x1.
- No abilities.
- `dying_backwards` root motion is **accepted**: the hips drift about 0.93 m back, so the corpse lies about ⅔ of a cell
  behind once the figure is scaled to 1.3 m. Nothing strips it.
- No new code. Every step is data, assets or docs, and the existing pipelines do the work: `ContentIndex`,
  `UnitTypeCompiler`, `MeshyImportRules`, `UnitVisualCatalog`, `ClipResolver`, `AttackAnimation`, and the sandbox type
  picker (`battle_sandbox.gd::_load_unit_ids`, which lists every unit automatically).

**Conventions (from earlier plans):** at execution start, copy this plan to
`docs/superpowers/plans/2026-12-21-assassin-unit.md`. Don't commit: the user commits. Use TDD where there is behaviour
to pin.

**Measured facts about `t4_assasin_daggers.glb`** (read from the GLB):

| Clip | Length | Hips drift | Use |
|------|--------|-----------|-----|
| `Idle_5` | 1.83 s | none | idle (loops by name) |
| `Running` | 0.62 s | none | move (loops) |
| `Attack_Dual_Stab` | 1.33 s | none | attack, impact 0.56 (frame 18/32) |
| `Sword_Parry_Backward_4` | 0.71 s | none | hit |
| `dying_backwards` | 2.17 s | −0.93 back, −0.88 down | death at ×1.4 → 1.55 s |
| `Walking`, `Sneaky_Walk` | — | Sneaky_Walk +1.22 | unused |

Meshes: `geometry_0` (4,330 tris) plus `DaggerLeft` and `DaggerRight` (66 tris each), 4,462 in total, which is within
the 1x1 budget of 6,000. There is one 2048² texture, which the import caps at 1024².

---

## Task 1: Rename the raw assets

- `raw_assets/f0_empire/units/`: rename `t4_assasin.glb`, `t4_assasin_build.py`, `t4_assasin_daggers.blend` and
  `t4_assasin_daggers.glb` to `t4_assassin*`.
- `t4_assassin_build.py`: update the docstring's run command. Rename the log prefix only if you want; nothing else
  references the old name.
- Optional reproducibility check: re-run the build with the new names. It overwrites the two outputs with equivalent
  content.
  `blender --background --factory-startup --python raw_assets/f0_empire/units/t4_assassin_build.py -- raw_assets/f0_empire/units/t4_assassin.glb raw_assets/f0_empire/units/t4_assassin_daggers.blend raw_assets/f0_empire/units/t4_assassin_daggers.glb`
  The log must show `impact share 0.562`.

## Task 2: Rules data (TDD)

1. **Failing test** in `godot_files/tests/sim/data/test_demo_content.gd` (the Assassin also joins the demo scenario,
   Task 5), modelled on `test_the_magi_noviate_is_in_the_sandbox` and reusing `_unit_of_type`.
   `test_the_assassin_is_in_the_sandbox` checks:
   - side 2 and size 1;
   - `BasicAttack.profile_for(unit).is_melee`;
   - the stat values above, read through `StatIds` (`ATTACK`, `DEFENCE`, `HP`, `SPEED`, `MOVEMENT`, `CRIT_CHANCE`,
     `CRIT_MULTIPLIER`, `ARMOR_PENETRATION` = 0);
   - the tags `infantry` and `human`;
   - `type.abilities.is_empty()`.
2. **Create** `godot_files/data/units/f0_empire/t4_assassin/assassin.tres` (`UnitDef`). Copy the shape of
   `data/units/f0_empire/t2_magi_noviate/magi_noviate.tres`. `stats` lists only non-default values (units-and-stats.md
   §4), so `attack_range` (default 1) and `armor_penetration` (default 0) are left out:
   ```
   id = &"assassin"
   display_name = "Assassin"
   stats = { attack 15, crit_chance 25, crit_multiplier 175, defence 30, hp 30, movement 6, speed 10 }
   tags = [&"infantry", &"human"]
   movement_mode = &"ground"
   ```
3. `test_data_integrity.gd` already compiles every unit and checks the family invariant: `t4_assassin` without its
   prefix is the base id, and the base has no parent. No change there.

## Task 3: Model asset and import settings

1. Copy `raw_assets/f0_empire/units/t4_assassin_daggers.glb` to
   `godot_files/assets/units/f0_empire/t4_assassin/assassin.glb`, then run
   `godot --headless --path godot_files --import`.
2. In `assassin.glb.import`, mirror `assets/units/f0_empire/t2_magi_noviate/magi_noviate.glb.import`:
   - `import_script/path="res://tools/import/meshy_unit_import.gd"`
   - `gltf/embedded_image_handling=1`
   - `meshes/generate_lods=true`
   - `skins/use_named_skins=true`

   Keep the `uid` Godot generated. Re-import.
3. In the extracted texture's `.png.import` (expected name `assassin_Image_0.png`; use whatever Godot writes), set
   `compress/mode=2`, `process/size_limit=1024`, `mipmaps/generate=true` and `detect_3d/compress_to=0`. Re-import.
4. The existing generic tests in `tests/client/units/test_unit_visual_data.gd` now cover this model with no edits:
   - the import pipeline settings;
   - texture compression and the 1024 cap;
   - the budget (the dagger meshes are counted, since `find_children` reaches the `BoneAttachment3D` children);
   - single-sided materials, including `DaggerSteel` and `DaggerGrip` through `MeshyImportRules.apply`;
   - loop-by-name: `Walking` loops and `Sneaky_Walk` doesn't, both consistent with `should_loop`.

## Task 4: Unit visual (TDD)

1. **Tests** in `test_unit_visual_data.gd`:
   - **DRY:** replace `test_the_shipped_catalog_has_the_magi_noviate` with
     `test_the_shipped_catalog_has_every_modelled_unit`. It loops over
     `const MODELLED_UNITS: Array[StringName] = [&"magi_noviate", &"assassin"]`, so the next unit adds one id instead
     of a new test.
   - New `test_assassin_stabs_with_both_daggers`: get the visual with `UnitVisualCatalog.load_default().visual_for(...)`
     (same lookup as `test_magi_noviate_shoots_fireballs`). Check that:
     - `ClipResolver.resolve(visual, UnitAction.ATTACK_MELEE, available).clip == &"Attack_Dual_Stab"`;
     - `visual.vfx_for(UnitAction.ATTACK_MELEE) == null`, so there is no projectile and melee keeps no default;
     - the instantiated model has `DaggerLeft` and `DaggerRight` meshes under `BoneAttachment3D` nodes, so the weapons
       follow the hands. Find the nodes by name with `find_child`, then check their parent class.
2. **Create** `godot_files/client/units/visuals/f0_empire/t4_assassin/assassin.tres` (`UnitVisualDef`). Copy the shape
   of `client/units/visuals/f0_empire/t2_magi_noviate/magi_noviate.tres`, without `vfx`:
   - `unit_id = &"assassin"`, `scene` = `assassin.glb`, `height = 1.3`, `yaw_degrees = 0` (the build script says
     +Z = front).
   - `clips`:

     | Action | `ClipSpec` |
     |--------|-----------|
     | `idle` | `Idle_5`, loop |
     | `move` | `Running`, loop, speed 1.2 (tune by eye) |
     | `attack` | `Attack_Dual_Stab`, speed 1.0, impact 0.56 |
     | `hit` | `Sword_Parry_Backward_4`, speed 1.0 |
     | `death` | `dying_backwards`, speed 1.4 (≈ 1.55 s) |

   - Use the generic `attack` key, not `attack_melee`. `UnitAction.FALLBACK` then resolves both melee and ranged, and
     the generic test requires `ATTACK_RANGED` to resolve.
   - Leave out `vfx` and `vfx_tint`: melee has no default effect (`test_battle_vfx.gd::test_melee_has_no_default`).
3. The generic tests also check:
   - every clip exists;
   - the core actions resolve;
   - the death lasts 1–2 s;
   - the visual sits at the path mirroring the unit (`visuals/f0_empire/t4_assassin/assassin.tres` ↔
     `data/units/f0_empire/t4_assassin/assassin.tres`).

## Task 5: Demo sandbox placement

This follows the Magi precedent. The type picker already lists the Assassin; placing it in the demo makes it visible
on first launch.

- `godot_files/tools/generate_demo_content.gd`: append `[&"assassin", 2, Vector2i(6, 10), 4]` as the **last** entry
  of `PLACEMENTS`. Appending keeps the existing unit ids. (6, 10) is open ground clear of the walker (5..6, 7..8) and
  the veteran (4, 9). The tool's `BattleFactory.from_scenario` check rejects any overlap.
- Regenerate: `godot --headless --path godot_files -s res://tools/generate_demo_content.gd`. This rewrites
  `data/scenarios/demo_sandbox.tres`. The user may have unsaved editor changes in that file, so make sure it isn't open
  in the editor first.
- Add a row for the Assassin to the placement table in `docs/combat design/combat-map.md` §14 (next to the Magi row,
  line ~387).

## Task 6: Docs

- `docs/factions/empire.md`, Tier 4: replace `Assasins >` with an entry in the file's format:
  `Assassin|Imperial knife-fighter who closes fast and strikes with twin daggers|Melee striker|infantry, human|none (basic melee attack) >`.
  Follow it with a data line like the Magi's:
  `data/units/f0_empire/t4_assassin/assassin.tres`; visual: `client/units/visuals/f0_empire/t4_assassin/`.
  The file has the user's uncommitted edits: edit only this entry.
- `docs/art/unit-models.md`, "Example: Assassin" section:
  - retitle it to `f0_empire/t4_assassin` and fix the raw file names;
  - drop "not in the game yet";
  - give the final clip mapping (idle `Idle_5`, move `Running` ×1.2, attack `Attack_Dual_Stab` impact 0.56,
    hit `Sword_Parry_Backward_4`, death `dying_backwards` ×1.4);
  - note that the death's backward root motion is accepted (the corpse lies about ⅔ of a cell back).
- No `CLAUDE.md` change: nothing architectural changes.

## Verification

1. `godot --headless --path godot_files --import`.
2. Run the focused test files with `-gselect`: `test_unit_visual_data.gd`, `test_demo_content.gd`,
   `test_data_integrity.gd`, `test_unit_visual_catalog.gd`. Then run the full suite:
   `godot --headless --path godot_files -s res://addons/gut/gut_cmdln.gd -gdisable_colors`. Check the count of tests
   that ran, and look for "ObjectDB instances were leaked".
3. Boot check for leaks: `godot --headless --path godot_files --verbose --quit-after 120`.
4. Look at it in the windowed sandbox (`godot --path godot_files`), and tune only the numbers in the visual `.tres`:
   - its size on the ring and that it faces the board centre;
   - the daggers held in idle and while running;
   - the run speed against the path tween;
   - the stab, where the lunge peak lines up with the left stab at impact 0.56;
   - the parry on hit;
   - the backward death (drift accepted).

   Add one more Assassin through the deployment panel's type picker to confirm the picker lists it. Optional
   screenshots: `tools/combat_ui_capture.gd`.

**Heads-up, not part of this plan:** the working tree's `magi_noviate.tres` has `attack_range = 5`, but
`test_demo_content.gd::test_the_magi_noviate_is_in_the_sandbox` expects 4. The full suite will report that failure
until the data or the test is reconciled.
