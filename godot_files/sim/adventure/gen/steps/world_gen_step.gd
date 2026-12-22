class_name WorldGenStep
extends RefCounted
## One step of the world generator (strategic-map-generation.md §4). Stateless: everything it makes is in the context.


func run(_ctx: WorldGenContext) -> void:
	push_error("WorldGenStep.run must be overridden")
