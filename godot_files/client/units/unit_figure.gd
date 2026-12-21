class_name UnitFigure
extends Node3D
## The visible body of a unit, interchangeable between implementations (ModelFigure: an animated model;
## BlockFigure: the placeholder box). Figures only play semantic actions (UnitAction) and report timing;
## choreography (paths, lunges, projectiles, popups) lives in the event animations. The figure's local +Z is
## its front; UnitView turns it.


## Starts `action`. Returns FigureTiming.none() when this figure has nothing to play for it.
func play(_action: StringName) -> FigureTiming:
	return FigureTiming.none()


## Loops the move action while moving, back to idle after.
func set_moving(_moving: bool) -> void:
	pass


## Height of the figure's top above the ground (the label goes above it).
func top_height() -> float:
	push_error("UnitFigure.top_height not overridden")
	return 0.0


## Horizontal radius of the body on the board (how close a melee weapon must get to touch it).
func body_radius() -> float:
	push_error("UnitFigure.body_radius not overridden")
	return 0.0
