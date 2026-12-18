class_name BattleVfx
extends RefCounted
## Picks the effect a battle event plays (docs/design/vfx.md): a unit's own VFX slot (UnitVisualDef.vfx), an
## ability's visual (AbilityVisualCatalog), else the defaults (BattleVfxDefaults). Owns the VfxPlayer of the
## units stage. Created once per stage in a composition root; the event animations share it.

var player: VfxPlayer
var _abilities: AbilityVisualCatalog
var _defaults: BattleVfxDefaults


static func create(host: Node3D, abilities: AbilityVisualCatalog, defaults: BattleVfxDefaults) -> BattleVfx:
	var vfx := new()
	vfx.player = VfxPlayer.new(host)
	vfx._abilities = abilities
	vfx._defaults = defaults
	return vfx


## The shipped ability visuals and defaults.
static func create_default(host: Node3D) -> BattleVfx:
	return create(host, AbilityVisualCatalog.load_default(), load(BattleVfxDefaults.PATH))


## The effect of a unit's `action` (an attack): its visual's slot, else the default; null = none.
func attack_vfx(visual: UnitVisualDef, action: StringName) -> VfxDef:
	var own := visual.vfx_for(action) if visual != null else null
	return own if own != null else UnitAction.lookup(_defaults.attack, action)


## How the ability looks: its own visual, else the default.
func ability_visual(ability_id: StringName) -> AbilityVisualDef:
	var own := _abilities.visual_for(ability_id) if _abilities != null else null
	return own if own != null else _defaults.ability
