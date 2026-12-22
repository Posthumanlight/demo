class_name UnitVisualDef
extends Resource
## How a unit type looks and animates on the battle board (client only; rules data never refers to it).
## One file per visual, client/units/visuals/<faction>/<family>/<unit id>.tres, keyed by `unit_id`.
## Upgrades without their own visual use their base's (UnitVisualCatalog.visual_for).

@export var unit_id: StringName
## The imported model (.glb) scene. Its first AnimationPlayer provides the clips.
@export var scene: PackedScene
## World height of the model on the board (a grid cell is 1.0 wide). The model is scaled uniformly to it.
@export var height: float = 1.3
## Turns the model so its front faces the figure's forward (+Z) direction.
@export var yaw_degrees: float = 0.0
## UnitAction id -> clip. Actions left out fall back (UnitAction.FALLBACK) or play nothing.
@export var clips: Dictionary[StringName, ClipSpec] = {}
## The body's hit shapes: where melee weapons touch it. Null = an upright capsule from the mesh's bounds.
@export var hurt_body: HurtBody
## UnitAction id -> the action's visual effect (docs/design/vfx.md). Actions fall back like clips
## (UnitAction.FALLBACK); an action with none uses the defaults (VfxDefaults).
@export var vfx: Dictionary[StringName, VfxDef] = {}
## Tint for this unit's tintable VFX pieces (e.g. the default shot's orb).
@export var vfx_tint: Color = Color(1.0, 0.9, 0.4)


## The effect for `action` (or its fallback), or null.
func vfx_for(action: StringName) -> VfxDef:
	return UnitAction.lookup(vfx, action)
