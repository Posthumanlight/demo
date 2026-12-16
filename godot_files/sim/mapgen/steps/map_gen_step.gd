class_name MapGenStep
extends RefCounted
## One stage of the generation pipeline (procedural-battle-maps.md §5). A step reads and writes the context.


func run(_ctx: MapGenContext) -> void:
	push_error("MapGenStep.run must be overridden")
	assert(false, "MapGenStep.run must be overridden")
