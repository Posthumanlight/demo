class_name MapGenBiome
extends Resource
## Maps the generator's terrain roles to TerrainDefs (procedural-battle-maps.md §5.5). `water` may be null
## (a biome without water); water cells then use `high_obstacle`.

@export var id: StringName = &""
@export var open: TerrainDef
@export var rough: TerrainDef
@export var low_obstacle: TerrainDef
@export var high_obstacle: TerrainDef
@export var water: TerrainDef


func terrain_for(role: int) -> TerrainDef:
	match role:
		TerrainRole.ROUGH:
			return rough
		TerrainRole.LOW_OBSTACLE:
			return low_obstacle
		TerrainRole.HIGH_OBSTACLE:
			return high_obstacle
		TerrainRole.WATER:
			return water if water != null else high_obstacle
	return open


## The first terrain role (in TerrainRole order) this biome turns into `def`; -1 if none. A biome without water
## maps water to `high_obstacle`, so that def reads back as HIGH_OBSTACLE.
func role_of(def: TerrainDef) -> int:
	for role in [TerrainRole.OPEN, TerrainRole.ROUGH, TerrainRole.LOW_OBSTACLE, TerrainRole.HIGH_OBSTACLE,
			TerrainRole.WATER]:
		if terrain_for(role) == def:
			return role
	return -1


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if open == null:
		errors.append("biome '%s' has no open terrain" % id)
	if rough == null:
		errors.append("biome '%s' has no rough terrain" % id)
	if low_obstacle == null:
		errors.append("biome '%s' has no low obstacle terrain" % id)
	if high_obstacle == null:
		errors.append("biome '%s' has no high obstacle terrain" % id)
	return errors
