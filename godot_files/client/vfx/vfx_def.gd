class_name VfxDef
extends Resource
## One visual effect (docs/design/vfx.md): up to four phases, each a VfxPiece scene. `launch` plays at the
## source, `travel` flies along `trajectory` to the destination, `beam` (a VfxBeam) fills the whole way at once,
## `impact` plays at the destination. Client-only data; any phase may be left out. VfxPlayer plays it; event
## playback resumes on arrival (+ `impact_hold_seconds`).

@export var id: StringName
@export var launch: PackedScene
@export var travel: PackedScene
## Laid from the source to the destination, at the same moment as the impact.
@export var beam: PackedScene
@export var impact: PackedScene
## Null = a straight line.
@export var trajectory: VfxTrajectory
## World units per second while travelling; the travel time is clamped to [min, max].
@export var speed: float = 10.0
@export var min_travel_seconds: float = 0.1
@export var max_travel_seconds: float = 0.8
## Seconds the launch plays before the travel piece leaves.
@export var launch_lead_seconds: float = 0.0
## How far toward the destination the effect starts from the given source point (a hand, a muzzle).
@export var muzzle_forward: float = 0.0
## Seconds event playback waits after the impact before moving on.
@export var impact_hold_seconds: float = 0.0


func trajectory_or_default() -> VfxTrajectory:
	return trajectory if trajectory != null else StraightTrajectory.new()


## Travel time over `distance` at `speed`, clamped. No speed = the longest time.
func travel_seconds(distance: float) -> float:
	if speed <= 0.0:
		return max_travel_seconds
	return clampf(distance / speed, min_travel_seconds, max_travel_seconds)


func has_travel() -> bool:
	return travel != null
