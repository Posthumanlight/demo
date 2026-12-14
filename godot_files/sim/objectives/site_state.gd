class_name SiteState
extends RefCounted
## One objective site during a battle: where it is and which side owns it (0 = nobody; sides are 1-based).
## Changed only by ObjectiveService, through BattleObjectives.

var id: StringName
var display_name: String = ""
var cell := Vector2i.ZERO
var owner_side: int = 0
