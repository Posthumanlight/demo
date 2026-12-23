class_name WorldStyle
extends Resource
## The looks of every terrain of the adventure map: data, so a new terrain needs a look here and no code.

## The slices of the ground texture, in its order (raw_assets/world/build_ground.py).
@export var layers: Array[StringName] = []
@export var looks: Array[TerrainLook] = []
## For terrain without a look of its own.
@export var fallback: TerrainLook


func look_for(terrain: StringName) -> TerrainLook:
	for look in looks:
		if look.terrain == terrain:
			return look
	return fallback


## Place of a ground layer in the texture, -1 for an unknown one.
func layer_index(ground: StringName) -> int:
	return layers.find(ground)
