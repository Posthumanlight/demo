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
## Colour of this unit's ranged-attack projectile.
@export var projectile_color: Color = Color(1.0, 0.9, 0.4)
