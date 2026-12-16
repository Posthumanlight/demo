class_name MapChecks
extends RefCounted
## The generator's checks in repair order (procedural-battle-maps.md §7).


static func default() -> Array[MapCheck]:
	var checks: Array[MapCheck] = [
		ConnectivityCheck.new(),
		CapacityCheck.new(),
		RouteCheck.new(),
		ChokeWidthCheck.new(),
		FrontWidthCheck.new(),
		ShapeCheck.new(),
		ObjectiveAccessCheck.new(),
		ContactTurnsCheck.new(),
		FairnessCheck.new(),
	]
	return checks
