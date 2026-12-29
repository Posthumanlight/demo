class_name SitesView
extends Node3D
## One marker (a ring and a flag pole) per objective site, coloured by the owning side (grey when unowned).
## Built from the state at start; recoloured by the site_captured event afterwards.

const NEUTRAL_COLOR := Color(0.6, 0.6, 0.6)
## Radii in tiles, a little inside a unit's ring (UnitView), so that both can be seen.
const RING_INNER := 0.27
const RING_OUTER := 0.36
const POLE_HEIGHT := 0.9

var _palette: SidePalette
var _markers: Dictionary[StringName, Node3D] = {}
## Of a site's pole and flag.
var _materials: Dictionary[StringName, StandardMaterial3D] = {}
var _rings: Dictionary[StringName, Mesh] = {}


func build(state: BattleState, palette: SidePalette) -> void:
	_palette = palette
	for child in get_children():
		child.queue_free()
	_markers.clear()
	_materials.clear()
	_rings.clear()
	if not state.objectives.has_vp_play():
		return
	for site in state.objectives.sorted_sites():
		_add_marker(site.id, site.cell, site.display_name)
		set_site_owner(site.id, site.owner_side)


func register_animations(player: EventPlayer) -> void:
	player.register(SiteCapturedEvent.TYPE, play_capture)


func has_marker(site_id: StringName) -> bool:
	return _markers.has(site_id)


func marker_color(site_id: StringName) -> Color:
	var material: StandardMaterial3D = _materials.get(site_id)
	return material.albedo_color if material != null else Color.TRANSPARENT


## Recolours a marker: the side's colour, grey for side 0.
func set_site_owner(site_id: StringName, side: int) -> void:
	var material: StandardMaterial3D = _materials.get(site_id)
	if material == null:
		return
	material.albedo_color = _palette.color_for(side) if side > 0 else NEUTRAL_COLOR
	GroundMark.set_color(_rings[site_id], material.albedo_color)


func play_capture(event: SiteCapturedEvent) -> void:
	set_site_owner(event.site_id, event.side)
	var marker: Node3D = _markers.get(event.site_id)
	if marker == null:
		return
	var tween := create_tween()
	tween.tween_property(marker, "scale", Vector3(1.0, 1.4, 1.0), 0.1)
	tween.tween_property(marker, "scale", Vector3.ONE, 0.15)
	await tween.finished


func _add_marker(site_id: StringName, cell: Vector2i, display_name: String) -> void:
	var root := Node3D.new()
	root.name = "Site_%s" % site_id
	var material := StandardMaterial3D.new()
	material.albedo_color = NEUTRAL_COLOR

	var ring := GroundMark.ring(BoardCoords.CELL_SIZE * RING_INNER, BoardCoords.CELL_SIZE * RING_OUTER, NEUTRAL_COLOR)
	root.add_child(GroundMark.node(ring))

	var pole := MeshInstance3D.new()
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.06, POLE_HEIGHT, 0.06)
	pole_mesh.material = material
	pole.mesh = pole_mesh
	pole.position = Vector3(0.0, POLE_HEIGHT * 0.5, 0.0)
	root.add_child(pole)

	var flag := MeshInstance3D.new()
	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(0.3, 0.2, 0.03)
	flag_mesh.material = material
	flag.mesh = flag_mesh
	flag.position = Vector3(0.18, POLE_HEIGHT - 0.1, 0.0)
	root.add_child(flag)

	var label := Label3D.new()
	label.text = display_name if display_name != "" else String(site_id)
	RenderOrder.world_label(label)
	label.font_size = 40
	label.outline_size = 10
	label.pixel_size = 0.006
	label.position = Vector3(0.0, POLE_HEIGHT + 0.25, 0.0)
	root.add_child(label)

	add_child(root)
	root.position = BoardCoords.cell_center(cell)
	_markers[site_id] = root
	_materials[site_id] = material
	_rings[site_id] = ring
