class_name UnitsView
extends Node3D
## The units on the battle board: one UnitView per living unit, built from sim state, and the stage the event
## animations (client/units/animations, wired by UnitEventAnimations.register) play on. It holds no
## animation code itself and never changes battle state.

var _state: BattleState
var _palette: SidePalette
var _factory: FigureFactory
var _views: Dictionary[int, UnitView] = {}
var _names: Dictionary[int, String] = {}
var _sizes: Dictionary[int, int] = {}


## `factory` decides each unit's figure (models from the visual catalog, else blocks).
func build(state: BattleState, palette: SidePalette, factory: FigureFactory = null) -> void:
	_state = state
	_palette = palette
	_factory = factory if factory != null else FigureFactory.new()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_views.clear()
	for unit in state.sorted_units():
		add_unit(unit)


## Creates the view of a unit at `anchor` with `count` creatures (default: the unit's own; a revived stack
## passes its event's values). New views face the board centre.
func add_unit(unit: BattleUnit, anchor := Reachability.NO_ANCHOR, count := -1) -> UnitView:
	var color := _palette.color_for(unit.side)
	var view := UnitView.create(_factory.make(unit, color), unit.size(), color)
	view.name = "Unit_%d" % unit.id
	_names[unit.id] = unit.display_name()
	_sizes[unit.id] = unit.size()
	view.set_label(label_text(unit.id, unit.health.count if count < 0 else count))
	view.position = position_for(unit.id, unit.anchor if anchor == Reachability.NO_ANCHOR else anchor)
	_views[unit.id] = view
	add_child(view)
	view.face(BoardCoords.board_center(_state.grid))
	return view


func has_unit(unit_id: int) -> bool:
	return _views.has(unit_id)


## The unit's view, or null (dead or unknown).
func view(unit_id: int) -> UnitView:
	return _views.get(unit_id)


## Removes the unit's view from the board's bookkeeping (it stays in the scene); the caller frees it.
func take_view(unit_id: int) -> UnitView:
	var taken: UnitView = _views.get(unit_id)
	_views.erase(unit_id)
	return taken


## Ground-level centre of the unit's footprint at `anchor`, in this node's space.
func position_for(unit_id: int, anchor: Vector2i) -> Vector3:
	return BoardCoords.footprint_center(anchor, _sizes[unit_id])


func label_text(unit_id: int, count: int) -> String:
	return "%s x%d\n#%d" % [_names[unit_id], count, unit_id]


## The unit's static data (type, side, size), living or dead. Null if the battle never had it.
func unit_or_corpse(unit_id: int) -> BattleUnit:
	if _state == null:
		return null
	var unit := _state.unit(unit_id)
	return unit if unit != null else _state.corpse(unit_id)


## The unit's visual (living or dead), or null (a block figure, or unknown).
func visual_for(unit_id: int) -> UnitVisualDef:
	var unit := unit_or_corpse(unit_id)
	return _factory.visual_for(unit) if unit != null else null


## Tint for the unit's VFX: its visual's, else the default.
func vfx_tint(unit_id: int) -> Color:
	var visual := visual_for(unit_id)
	return visual.vfx_tint if visual != null else UnitVisualDef.new().vfx_tint


## Adds a transient effect node (projectile, popup, flash) to the board. The effect frees itself.
func spawn(node: Node3D) -> void:
	add_child(node)


## The next frame's start: for animations that run on the frame clock (`get_process_delta_time`), in step with the
## figures' AnimationPlayers.
func next_frame() -> Signal:
	return get_tree().process_frame


func wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds).timeout
