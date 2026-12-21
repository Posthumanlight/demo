class_name BlockFigure
extends UnitFigure
## The placeholder figure: a box in the side colour, sized to the footprint (units without a model).
## It has no clips; the event animations use their generic effects (lunge, squash) for it.

var _top := 0.0
var _radius := 0.0


static func create(size: int, color: Color, lift: float) -> BlockFigure:
	var figure := new()
	figure.name = "BlockFigure"
	var body_height := 0.45 + 0.25 * size
	var width := size * BoardCoords.CELL_SIZE * 0.7
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, body_height, width)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	body.mesh = mesh
	body.position = Vector3(0.0, body_height * 0.5 + lift, 0.0)
	figure.add_child(body)
	figure._top = body_height + lift
	figure._radius = width * 0.5
	return figure


func top_height() -> float:
	return _top


func body_radius() -> float:
	return _radius
