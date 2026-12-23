class_name NodeChildren
extends RefCounted
## Emptying a node that is about to be built again.


## Takes all children out at once, so that their names are free and nothing counts them any more, and frees them at the
## end of the frame.
static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
