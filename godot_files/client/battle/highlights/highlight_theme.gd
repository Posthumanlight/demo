class_name HighlightTheme
extends Resource
## All highlight layers in draw order (later = on top), plus the grid and board-edge look.

## The data texture packs one bit per layer into two 8-bit channels.
const MAX_LAYERS := 16
const MAX_EDGE_WIDTH := 0.25

@export var layers: Array[HighlightLayerStyle] = []
@export var grid_color := Color(0, 0, 0, 0.18)
@export var grid_width_px := 1.0
## Cell size on screen (px) where the grid starts and finishes fading in.
@export var grid_fade_px := Vector2(6, 14)
@export var border_color := Color(0.95, 0.92, 0.8, 0.7)
## Board-edge line width, as a fraction of a cell.
@export var border_width := 0.05


## Index (= bit) of the layer with this id, or -1.
func index_of(id: StringName) -> int:
	for i in layers.size():
		if layers[i] != null and layers[i].id == id:
			return i
	return -1


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if layers.size() > MAX_LAYERS:
		errors.append("%d layers, at most %d fit the data texture" % [layers.size(), MAX_LAYERS])
	var seen := {}
	for layer in layers:
		if layer == null:
			errors.append("null layer")
			continue
		if layer.id == &"":
			errors.append("layer without an id")
		elif seen.has(layer.id):
			errors.append("duplicate layer '%s'" % layer.id)
		seen[layer.id] = true
		if layer.edge_width < 0.0 or layer.edge_width > MAX_EDGE_WIDTH:
			errors.append("layer '%s': edge_width %s outside 0..%s" % [layer.id, layer.edge_width, MAX_EDGE_WIDTH])
	return errors
