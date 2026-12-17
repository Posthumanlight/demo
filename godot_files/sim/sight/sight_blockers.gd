class_name SightBlockers
extends RefCounted
## What blocks a line of sight, cell by cell (docs/design/attacks-and-damage.md §3.2). A strategy SightLine asks;
## new kinds of blocking are new subclasses, never a copy of the trace. Built once per query.


## True if a line passing through `cell` is blocked there. Cells off the board never block.
func blocks(_cell: Vector2i) -> bool:
	push_error("SightBlockers.blocks is abstract")
	return false
