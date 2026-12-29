class_name HeroRoute
extends RefCounted
## The way of a hero to a place, as far as it is known today (RoutePlanner).

## Every tile, without the one the hero stands on.
var path: Array[Vector2i] = []
## Per step the day it is walked on; 0 = today.
var day_of_step := PackedInt32Array()
## Step index -> who stops the hero there. The next step is another order: the same day, or the next one if the meeting costs
## the hero its movement (ContactRule.clears_the_way).
var stops: Dictionary[int, ContactRule] = {}
## How many steps the next order can take: today's, up to the first stop.
var today_steps := 0


func today() -> Array[Vector2i]:
	return path.slice(0, today_steps)


## How many days the whole way takes, today included.
func days() -> int:
	return day_of_step[-1] + 1
