class_name TerritoryLink
extends RefCounted
## Two territories an army can walk between: along an open border inside a region, or through a crossing between two
## regions. `a` is always the lower territory index.

enum Kind { OPEN, CROSSING }

var a := 0
var b := 0
var kind: Kind = Kind.OPEN
## Crossings only: the corridor's tiles, its centre and the guard standing there (0 = unguarded).
var cells: Array[Vector2i] = []
var centre := Vector2i.ZERO
var guard_id := 0


static func open(p_a: int, p_b: int) -> TerritoryLink:
	var out := new()
	out.a = mini(p_a, p_b)
	out.b = maxi(p_a, p_b)
	return out


static func crossing(p_a: int, p_b: int, p_cells: Array[Vector2i], p_centre: Vector2i) -> TerritoryLink:
	var out := open(p_a, p_b)
	out.kind = Kind.CROSSING
	out.cells = p_cells
	out.centre = p_centre
	return out


func is_crossing() -> bool:
	return kind == Kind.CROSSING


## The territory at the other end.
func other(territory: int) -> int:
	return b if territory == a else a


func to_dict() -> Dictionary:
	var out := {"a": a, "b": b, "kind": kind}
	if is_crossing():
		out.merge({"cells": SimCodec.encode_path(cells), "centre": SimCodec.encode_cell(centre), "guard": guard_id})
	return out


static func read(reader: JsonReader, size: Vector2i, territory_count: int) -> TerritoryLink:
	var out := open(reader.int_field("a", 0, territory_count - 1), reader.int_field("b", 0, territory_count - 1))
	out.kind = reader.int_field("kind", Kind.OPEN, Kind.CROSSING) as Kind
	if out.is_crossing():
		out.cells = reader.cells_field("cells", size)
		out.centre = reader.cell_field("centre", size)
		out.guard_id = reader.int_field("guard", 0, AdventureObject.MAX_ID)
	reader.finish()
	return out
