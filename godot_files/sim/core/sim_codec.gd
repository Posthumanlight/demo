class_name SimCodec
extends RefCounted
## JSON-friendly encoding of sim value types, shared by orders and events.
## Vectors become [x, y] arrays; numbers may come back as floats from JSON, so decode with int().


static func encode_cell(cell: Vector2i) -> Array:
	return [cell.x, cell.y]


static func decode_cell(data: Array) -> Vector2i:
	return Vector2i(int(data[0]), int(data[1]))


static func encode_path(path: Array[Vector2i]) -> Array:
	var out := []
	for cell in path:
		out.append(encode_cell(cell))
	return out


static func decode_path(data: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for item: Array in data:
		out.append(decode_cell(item))
	return out
