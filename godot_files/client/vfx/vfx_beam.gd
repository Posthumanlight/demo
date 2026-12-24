class_name VfxBeam
extends VfxPiece
## A piece that fills the whole way from the source to the destination at once (docs/design/vfx.md §2): VfxPlayer
## puts its root at the source, facing the destination (+Z), and stretches it to the distance. When it stops, its
## stretched nodes narrow to nothing while the particles finish.

## Thickness of a closed beam: not 0, which would make its basis singular.
const CLOSED := 0.001

## Nodes whose meshes are one unit long along +Z (0 to 1): scaled to the beam's length, their thickness stays.
@export var stretch_nodes: Array[NodePath] = []
## CPUParticles3D that emit from a box: the box is centred on the beam and reaches both ends.
@export var spread_emitters: Array[NodePath] = []
## Seconds the stretched nodes take to narrow away on stop. At most `fade_seconds` (then the piece is freed).
@export var close_seconds: float = 0.15


func stretch(length: float) -> void:
	for path in stretch_nodes:
		var node := get_node_or_null(path) as Node3D
		if node != null:
			node.scale.z = length
	for path in spread_emitters:
		var particles := get_node_or_null(path) as CPUParticles3D
		if particles != null:
			particles.position.z = length * 0.5
			particles.emission_box_extents.z = length * 0.5


func stop() -> void:
	if not is_stopped() and is_inside_tree() and close_seconds > 0.0:
		var tween := create_tween().set_parallel(true)
		for path in stretch_nodes:
			var node := get_node_or_null(path) as Node3D
			if node != null:
				tween.tween_property(node, "scale", Vector3(CLOSED, CLOSED, node.scale.z), close_seconds)
	super()
