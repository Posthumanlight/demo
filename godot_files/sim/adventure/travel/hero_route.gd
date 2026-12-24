class_name HeroRoute
extends RefCounted
## The way of a hero to a place, as far as it is known today (RoutePlanner).

## Every tile, without the one the hero stands on.
var path: Array[Vector2i] = []
## Per step the day it is walked on; 0 = today.
var day_of_step := PackedInt32Array()
## Step index -> who stops the hero there and ends its day.
var stops: Dictionary[int, ContactRule] = {}
## How many steps the hero can be ordered to walk today.
var today_steps := 0


func today() -> Array[Vector2i]:
	return path.slice(0, today_steps)


## How many days the whole way takes, today included.
func days() -> int:
	return day_of_step[-1] + 1
