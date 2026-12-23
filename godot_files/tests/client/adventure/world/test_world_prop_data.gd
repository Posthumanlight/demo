extends GutTest
## The prop models of the world map (docs/art/strategic-map-graphics.md): their budget and their size.

const STYLE := preload("res://client/adventure/world/world_style.tres")
const MAX_KINDS := 8
const MAX_TRIANGLES := 150


func _used() -> Dictionary:
	var out := {}
	for look in STYLE.looks + [STYLE.fallback]:
		for rule in look.decor:
			out[rule.prop] = true
	return out


func test_every_prop_in_the_style_has_a_model() -> void:
	var used := _used()
	assert_lte(used.size(), MAX_KINDS)
	assert_eq(PropLibrary.ids().size(), used.size(), "no model without a use")
	for prop: StringName in used:
		assert_not_null(PropLibrary.mesh(prop), prop)
	assert_null(PropLibrary.mesh(&"spaceship"))


func test_props_fit_the_budget() -> void:
	for prop in PropLibrary.ids():
		var mesh := PropLibrary.mesh(prop)
		assert_eq(mesh.get_surface_count(), 1, prop)
		var arrays := mesh.surface_get_arrays(0)
		var triangles: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		gut.p("%s: %d triangles" % [prop, triangles])
		assert_between(triangles, 1, MAX_TRIANGLES, prop)
		assert_eq((arrays[Mesh.ARRAY_COLOR] as PackedColorArray).size(),
				(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "%s has painted vertices" % prop)


func test_props_are_one_unit_high_on_the_ground() -> void:
	for prop in PropLibrary.ids():
		var box := PropLibrary.mesh(prop).get_aabb()
		assert_almost_eq(box.position.y, 0.0, 0.01, prop)
		assert_almost_eq(box.end.y, 1.0, 0.01, prop)
		assert_almost_eq(box.get_center().x, 0.0, 0.12, prop)
		assert_almost_eq(box.get_center().z, 0.0, 0.12, prop)
		assert_lte(maxf(box.size.x, box.size.z), 1.7, prop)
