class_name WorldScale
extends RefCounted
## How big things are on the adventure map (docs/strategic design/world-map-view.md §1): 1 tile = 1 world unit.

const HERO_HEIGHT := 1.3
## Nothing may hide more ground behind it than this, seen from the closest zoom.
const HIDDEN_TILES := 1.0
## The camera's pitch at the closest zoom (adventure_camera.tres), its flattest.
const NEAR_PITCH_DEGREES := 55.0


## How high something may be `depth` tiles in front of its north edge.
static func max_height(depth: float) -> float:
	return (HIDDEN_TILES + depth) * tan(deg_to_rad(NEAR_PITCH_DEGREES))
