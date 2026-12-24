class_name VisitEffect
extends MapObjectEffect
## Fires when an army enters the object's visit tile.


## The window it shows, by which it can be shown again at any time without running the effect; empty = none.
func window(_def: MapObjectDef) -> StringName:
	return &""


## Does it. `context` is a VisitContext; untyped here, because the map objects' data refers to this class and the context
## refers back to the data (a cycle leaks in Godot 4.7). Subclasses must override.
func apply(_context: RefCounted) -> void:
	push_error("%s must override apply()" % get_script().resource_path)
	assert(false)
