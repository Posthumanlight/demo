class_name UnitFigure
extends Node3D
## The visible body of a unit, interchangeable between implementations (ModelFigure: an animated model;
## BlockFigure: the placeholder box). Figures only play semantic actions (UnitAction) and report timing;
## choreography (paths, lunges, projectiles, popups) lives in the event animations. The figure's local +Z is
## its front; UnitView turns it.


## Starts `action`. Returns FigureTiming.none() when this figure has nothing to play for it. `option`: which of
## melee_options(action) to play, for a melee attack that has several.
func play(_action: StringName, _option := 0) -> FigureTiming:
	return FigureTiming.none()


## The timing of every clip this figure could play for a melee attack, in the order `play` counts them (empty = no choice).
func melee_options(_action: StringName) -> Array[FigureTiming]:
	return []


## Loops the move action while moving, back to idle after.
func set_moving(_moving: bool) -> void:
	pass


## Stands still from now on, for figures that only mark a place: nothing of it is worked out again.
func freeze() -> void:
	pass


## Height of the figure's top above the ground (the label goes above it).
func top_height() -> float:
	push_error("UnitFigure.top_height not overridden")
	return 0.0


## The body in its current pose, in this figure's space: what melee weapons touch (StrikeContact).
func hit_volume() -> HitVolume:
	push_error("UnitFigure.hit_volume not overridden")
	return HitVolume.new()
