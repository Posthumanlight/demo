class_name VisitEffect
extends MapObjectEffect
## Fires when an army enters the object's visit tile.


## Whether it does nothing but show a window, so that it can be shown again at any time.
func opens_a_window() -> bool:
	return false


## Does it. `context` is a VisitContext; untyped here, because the map objects' data refers to this class and the context
## refers back to the data (a cycle leaks in Godot 4.7). Subclasses must override.
func apply(_context: RefCounted) -> void:
	push_error("%s must override apply()" % get_script().resource_path)
	assert(false)
