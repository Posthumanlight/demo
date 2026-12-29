class_name UnitVisualDef
extends Resource
## How a unit type looks and animates on the battle board (client only; rules data never refers to it).
## One file per visual, client/units/visuals/<faction>/<family>/<unit id>.tres, keyed by `unit_id`.
## Upgrades without their own visual use their base's (UnitVisualCatalog.visual_for).

@export var unit_id: StringName
## The imported model (.glb) scene. Its first AnimationPlayer provides the clips.
@export var scene: PackedScene
## Square picture with transparency for armies and lists; null = the unit's initials. tools/unit_portraits.gd renders one.
@export var portrait: Texture2D
## World height of the model on the board (a grid cell is 1.0 wide). The model is scaled uniformly to it.
@export var height: float = 1.3
## Turns the model so its front faces the figure's forward (+Z) direction.
@export var yaw_degrees: float = 0.0
## UnitAction id -> clip. Actions left out fall back (UnitAction.FALLBACK) or play nothing.
@export var clips: Dictionary[StringName, ClipSpec] = {}
## Further clips for the melee attack, for a unit whose feet must walk the step (a horse): each has footwork for its own
## ClipSpec.step. The one nearest to the step a strike needs is played (MeleeLunge.choose); `clips` holds the shortest.
@export var attack_steps: Array[ClipSpec] = []
## The body's hit shapes: where melee weapons touch it. Null = an upright capsule from the mesh's bounds.
@export var hurt_body: HurtBody
## UnitAction id -> the action's visual effect (docs/design/vfx.md). Actions fall back like clips
## (UnitAction.FALLBACK); an action with none uses the defaults (VfxDefaults).
@export var vfx: Dictionary[StringName, VfxDef] = {}
## Tint for this unit's tintable VFX pieces (e.g. the default shot's orb).
@export var vfx_tint: Color = Color(1.0, 0.9, 0.4)


## Every clip of the melee attack: the one in `clips` first, then attack_steps. Empty without an attack.
func melee_specs() -> Array[ClipSpec]:
	var specs: Array[ClipSpec] = []
	var first: ClipSpec = UnitAction.lookup(clips, UnitAction.ATTACK_MELEE)
	if first != null:
		specs.append(first)
		specs.append_array(attack_steps)
	return specs


## The effect for `action` (or its fallback), or null.
func vfx_for(action: StringName) -> VfxDef:
	return UnitAction.lookup(vfx, action)
