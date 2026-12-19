class_name HighlightGrid
extends RefCounted
## Pure CPU-side model of the per-cell highlight data texture: one bit per layer
## (up to 16) plus a footprint key, encoded as RGBA8 by `to_image`.

const MAX_LAYERS := 16

var _size: Vector2i
var _layer_count: int
var _bits: PackedInt32Array
var _keys: PackedByteArray


func _init(size: Vector2i, layer_count: int) -> void:
	_size = size
	_layer_count = clampi(layer_count, 0, MAX_LAYERS)
	_bits = PackedInt32Array()
	_bits.resize(size.x * size.y)
	_keys = PackedByteArray()
	_keys.resize(size.x * size.y)


func size() -> Vector2i:
	return _size


func set_cells(layer: int, cells: Array[Vector2i]) -> void:
	if not _valid_layer(layer):
		return
	clear(layer)
	var mask := 1 << layer
	for cell in cells:
		if _in_bounds(cell):
			_bits[_index(cell)] |= mask


func set_footprints(layer: int, rects: Array[Rect2i]) -> void:
	if not _valid_layer(layer):
		return
	clear(layer)
	var mask := 1 << layer
	for rect in rects:
		var key := footprint_key(rect.position)
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var cell := Vector2i(x, y)
				if _in_bounds(cell):
					var i := _index(cell)
					_bits[i] |= mask
					_keys[i] = key


func clear(layer: int) -> void:
	if not _valid_layer(layer):
		return
	var keep := ~(1 << layer)
	for i in _bits.size():
		_bits[i] &= keep


func clear_all() -> void:
	_bits.fill(0)
	_keys.fill(0)


func cells_in(layer: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _valid_layer(layer):
		return out
	var mask := 1 << layer
	for y in _size.y:
		for x in _size.x:
			if _bits[y * _size.x + x] & mask:
				out.append(Vector2i(x, y))
	return out


func bits_at(cell: Vector2i) -> int:
	return _bits[_index(cell)] if _in_bounds(cell) else 0


func key_at(cell: Vector2i) -> int:
	return _keys[_index(cell)] if _in_bounds(cell) else 0


## RGBA8, one pixel per cell: R = bits 0-7, G = bits 8-15, B = footprint key, A = 0.
func to_image() -> Image:
	var data := PackedByteArray()
	data.resize(_size.x * _size.y * 4)
	for i in _bits.size():
		data[i * 4] = _bits[i] & 0xFF
		data[i * 4 + 1] = (_bits[i] >> 8) & 0xFF
		data[i * 4 + 2] = _keys[i]
		data[i * 4 + 3] = 0
	return Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGBA8, data)


## Adjacent footprints (anchor offsets within +-3) never collide: 7x + 13y mod 255.
static func footprint_key(anchor: Vector2i) -> int:
	return posmod(7 * anchor.x + 13 * anchor.y, 255) + 1


static func footprint_rect(anchor: Vector2i, size: int) -> Rect2i:
	return Rect2i(anchor, Vector2i(size, size))


func _valid_layer(layer: int) -> bool:
	if layer < 0 or layer >= _layer_count:
		push_error("HighlightGrid: layer %d out of range 0..%d" % [layer, _layer_count - 1])
		return false
	return true


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _size.x and cell.y < _size.y


func _index(cell: Vector2i) -> int:
	return cell.y * _size.x + cell.x
