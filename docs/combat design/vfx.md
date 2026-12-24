# VFX (visual effects)

**Status:** Implemented for attacks and abilities on the battle screen. Sections marked *Future* are designed
but not active yet. Behaviour is covered by tests in `godot_files/tests/client/vfx/`,
`godot_files/tests/client/units/test_battle_vfx.gd` and `test_unit_event_animations.gd`.

VFX are the flashes, projectiles, sparks and bursts that show what happened in a battle. They are presentation
only: they never change game state, play no part in the simulation, replays or the server, and may use floats
and real time. (For buffs and debuffs, the rules sense of "effects", see [effects.md](effects.md).)

---

## 1. What an effect is

An effect (`VfxDef`, `client/vfx/defs/<id>.tres`) is a short timeline of up to four **phases**. Each phase is
a **piece**: a small scene (`.tscn`) that can be tuned in the editor.

| Phase | Where it plays | Example (fireball) |
|-------|----------------|--------------------|
| `launch` | At the source, moved `muzzle_forward` toward the destination | A puff of embers at the caster's hand |
| `travel` | Flies from the source to the destination along a `trajectory` | The fireball with its flame trail and sparks |
| `beam` | From the source to the destination, the whole way at once | Pyrolance's burning beam (the fireball has none) |
| `impact` | At the destination | A spark burst, a flame puff, a wisp of smoke |

Any phase may be left out: a beam attack is launch + beam + impact, a hit can be impact only.

### 1.1 Timing

- The launch plays first. The travel piece leaves `launch_lead_seconds` later.
- Travel takes `distance / speed` seconds, clamped to `[min_travel_seconds, max_travel_seconds]`, so long shots
  read as long and point-blank shots are still visible.
- **Event playback resumes on arrival**, plus the effect's `impact_hold_seconds`. Damage numbers and hit
  reactions (the next events) therefore land together with the impact. Fades and trails finish on their own
  and never hold up playback. A beam appears together with the impact and burns on while playback continues.
- Trajectories are `VfxTrajectory` classes. *Straight* is the only one now (and the default). *Future:* an arc
  (a lobbed shell) is one more class.

## 2. Pieces

Every piece scene's root is a `VfxPiece`. A piece looks after itself:

| Setting | Meaning |
|---------|---------|
| `hold_seconds` | Time at full intensity before a one-shot piece (launch, impact, cell) stops |
| `fade_seconds` | Time from stop to removal. Must be at least the longest particle lifetime |
| `tint_targets` | Nodes coloured by the unit's `vfx_tint` (particle colour or material albedo) |
| `hide_on_stop` | Nodes hidden the moment the piece stops (the fireball's core when it hits) |
| `fade_on_stop` | Nodes whose material alpha fades out over `fade_seconds` (a cell flash) |

When a piece stops, its continuous particle emitters turn off (live particles finish their life), and then it
removes itself. One-shot emitters (bursts) are left to finish their emission, so a burst looks the same in the
game as in the editor whatever the piece's `hold_seconds`. A piece faces its destination with its **+Z** side, like unit figures. Pieces never know about battles.

A **beam** piece's root is a `VfxBeam` (a `VfxPiece`), which the player stretches to the distance:

| Setting | Meaning |
|---------|---------|
| `stretch_nodes` | Nodes whose meshes are one unit long along +Z (0 to 1): scaled to the beam's length, same thickness |
| `spread_emitters` | Box-shaped particle emitters, centred on the beam and spread along all of it |
| `close_seconds` | How fast the stretched nodes narrow away when the beam stops |

## 3. Who plays what

| Event | Effect |
|-------|--------|
| Ranged attack | The attacker's `attack_ranged` effect, played at its clip's impact from its chest to the target's chest |
| Melee attack | The attacker steps toward the target (`MeleeLunge`). At each strike of its clip, its `attack_melee` effect's impact plays where the weapon touches the target's body. It doesn't delay the target's reaction (`impact_hold_seconds` isn't used) |
| Ability used | The ability's effect from the caster to the aim point, then its **cell piece** on every covered cell |

- **Units** list effects per action on their visual (`UnitVisualDef.vfx`, keyed like clips). An action without
  an effect falls back the way clips do (`attack_ranged` → `attack`). Upgrades use their base's visual until
  they get their own.
- **Abilities** get a visual of their own in `client/abilities/visuals/<ability id>.tres` (`AbilityVisualDef`:
  the effect, the cell piece and how long playback waits for the cells). A commander casts from off the board,
  so it gets only the impact at the aim point. The aim point is the target unit's chest, or the target cell
  0.3 above the ground.
- An ability visual with `to_area_end` runs its effect level from the caster to the far edge of the last covered
  cell instead, whichever tile on the way was tapped: a beam down the whole line, or up to the wall that stops it.
- An ability visual with `hits_together` has every target hit in the same moment (`AbilityHitGrouping`): each
  target's damage number, new count and death play side by side, and playback goes on when all are done. What the
  hits set off (triggers, victory points) plays afterwards. Without it the targets are hit one after another.
- **Defaults** (`client/units/vfx/battle_vfx_defaults.tres`) cover everything else: ranged attacks shoot a
  small orb in the unit's `vfx_tint`, melee strikes throw a few white sparks (`melee_hit.tres`), and abilities flash
  their cells purple.

## 4. Budget

The renderer is Compatibility on every platform, and Android is the tight one. `test_vfx_data.gd` enforces:

- **CPU particles only** (`CPUParticles3D`): they behave the same on every platform and have no shader-compile
  hitch on the first shot. No `GPUParticles3D`.
- **No lights.** Glow comes from unshaded, additive materials.
- At most **64 particles per piece** and **160 per effect** (the fireball uses 126, Pyrolance 142). The beam's share is
  checked by `test_vfx_beam.gd`.
- Particle textures are built in (`materials/soft_dot.tres`, a 64 px gradient), with no image assets. The
  shared materials are `particle_additive.tres` (sparks, bright cores) and `particle_mix.tres` (flames, smoke).
  Additive colour washes out to white over the bright board, so anything that must read as a colour uses mix
  blending.

## 5. Making a new effect

1. Build the piece scenes in `client/vfx/pieces/<effect>/`: a `VfxPiece` root, particles using the shared
   materials, and its settings (§2). Turn off shadows on every node.
2. Add `client/vfx/defs/<effect>.tres` (a `VfxDef` whose `id` is the file name) with the phases and timing.
3. Use it: add a slot to a unit's visual (`vfx`), or create an ability visual.
4. Tune it in the preview tool:
   `godot --path godot_files -s res://tools/vfx_preview.gd -- --vfx=<id> [--distance=4] [--tint=ff73d9]`
   (`--capture=<dir>` saves a few frames and quits).
5. Run the tests: `test_vfx_data.gd` checks the budget and the piece settings.

## 6. Examples

- **Magi Noviate's fireball** (`fireball.tres`): an ember flare at the hand; a yellow-white droplet core (round head
  toward the target, a tapered tail behind) with a soft
  orange glow, a flame trail and falling sparks, flying at 9 cells per second (0.12–0.6 s); a spark burst, a
  flame puff and a little smoke on the target, holding playback for 0.1 s.
- **Magi Synesis' Pyrolance** (`pyrolance.tres`, ability visual `pyrolance.tres`): the fireball's flare at the staff's
  crown; a white-hot core in an orange glow along the whole line, with flames, sparks and firelight on the ground,
  held for 0.3 s; the fireball's burst at the far end. Its core colour is above 1, so it stays white after tonemapping.
  The firelight lies 0.72 below the beam, which fits her height of 1.3.

## 7. Open questions / Future

- Arc trajectory; cell pieces that ripple outward instead of all at once.
- Effects for hits, deaths, revives and the start of a turn.
- A graphics-quality setting that scales particle counts down on weak phones.
