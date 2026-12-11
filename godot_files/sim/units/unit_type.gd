class_name UnitType
extends ActorType
## A compiled, immutable unit type: inheritance resolved, defaults filled, validated.
## Shared by every stack of this type. Built by UnitTypeCompiler.

var movement_mode: StringName
## Footprint size (the non-modifiable `size` stat), cached for the movement hot path.
var size: int
