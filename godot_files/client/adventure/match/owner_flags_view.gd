class_name OwnerFlagsView
extends Node3D
## A flag in its owner's colour on everything that belongs to a player (docs/strategic design/world-map-view.md §1). It stands
## at the south-east corner of the footprint, where it hides nothing. All flags are one draw call.

const HEIGHT := 1.5
const POLE_WIDTH := 0.08
const CLOTH := Vector3(0.75, 0.45, 0.04)
## From the corner of the footprint, in tiles.
const INSET := 0.12

var _state: AdventureState
var _palette: SidePalette
## Object id -> player.
var _owners: Dictionary[int, int] = {}
var _flags := MultiMeshInstance3D.new()


func _init() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _flag()
	_flags.name = "Flags"
	_flags.multimesh = multimesh
	add_child(_flags)


func build(state: AdventureState, palette: SidePalette) -> void:
	_state = state
	_palette = palette
	_owners.clear()
	for id in state.owned_objects():
		_owners[id] = state.owner_of(id)
	_draw()


func set_owner_of(object_id: int, player: int) -> void:
	_owners[object_id] = player
	_draw()


func register_animations(player: EventPlayer) -> void:
	player.register(SiteClaimedEvent.TYPE, func(event: SiteClaimedEvent) -> void:
		set_owner_of(event.object_id, event.player))


## Object id -> the colour of its flag.
func colors() -> Dictionary[int, Color]:
	var out: Dictionary[int, Color] = {}
	for id in _owners:
		out[id] = _palette.color_for(_owners[id])
	return out


## Where an object's flag stands, on the ground.
func place_of(object_id: int) -> Vector3:
	var end := _state.index.object(object_id).anchor + _state.index.object_def(object_id).size
	return Vector3(end.x - INSET, 0.0, end.y - INSET) * BoardCoords.CELL_SIZE


func _draw() -> void:
	var shown := colors()
	_flags.multimesh.instance_count = shown.size()
	var i := 0
	for id in shown:
		_flags.multimesh.set_instance_transform(i, Transform3D(Basis(), place_of(id)))
		_flags.multimesh.set_instance_color(i, shown[id])
		i += 1


static func _flag() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pole := BoxMesh.new()
	pole.size = Vector3(POLE_WIDTH, HEIGHT, POLE_WIDTH)
	tool.append_from(pole, 0, Transform3D(Basis(), Vector3(0.0, HEIGHT * 0.5, 0.0)))
	var cloth := BoxMesh.new()
	cloth.size = CLOTH
	tool.append_from(cloth, 0, Transform3D(Basis(), Vector3(-CLOTH.x * 0.5, HEIGHT - CLOTH.y * 0.5, 0.0)))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_color = MapBlockMeshes.IN_THE_SUN
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(material)
	return tool.commit()
