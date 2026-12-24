class_name EventGrouping
extends RefCounted
## Decides which events play at the same time (EventPlayer.group_with). Abstract.


## The lanes starting at `events[index]`: an Array of Arrays that share out an unbroken run of `events` from there.
## They play side by side, each lane in order. Empty when the event plays on its own.
func lanes(_events: Array, _index: int) -> Array:
	push_error("EventGrouping.lanes not overridden")
	return []
