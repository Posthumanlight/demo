class_name MapPreviewHud
extends CanvasLayer
## Controls of the adventure-map preview: template, seed, Generate, the look, the grid, saving and opening on the left;
## what the tapped tile holds on the right. It only asks (signals) and shows; MapPreview does the work.

signal generate_requested(template_id: StringName, seed_value: int)
## True for the strategic view, false for the close one.
signal look_requested(strategic: bool)
signal grid_requested(on: bool)
signal save_requested
signal open_requested(map_name: String)
signal back_requested
## Start a match on the map on screen.
signal play_requested
signal options_requested

const LEFT_WIDTH := 290
const RIGHT_WIDTH := 290
const TEXT_WIDTH := 260
const RANDOM_SEEDS := 1000000
## Space between the lines of a list, so that a finger hits the right one.
const LIST_SPACING := 26
## How many problems a message lists before it only counts the rest.
const MAX_ERRORS := 6

var _templates := OptionButton.new()
var _seed_box := LineEdit.new()
var _generate: Button
var _look: Button
var _grid: Button
var _save: Button
var _play: Button
var _saved := OptionButton.new()
var _open: Button
var _status := Label.new()
var _info := Label.new()
var _info_column: HudColumn
var _seed := 1
var _is_strategic := false
var _has_grid := true


func _ready() -> void:
	var column := HudColumn.new(false, LEFT_WIDTH)
	add_child(column)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	column.panel.add_child(box)
	_add_list(_templates, box)
	var seed_row := HBoxContainer.new()
	box.add_child(seed_row)
	TouchButton.make("-", func() -> void: set_map_seed(_seed - 1), seed_row)
	_seed_box.custom_minimum_size = Vector2(0, HudColumn.TOUCH_HEIGHT)
	_seed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_box.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	# The column takes no keyboard focus; the one box to type in does.
	_seed_box.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	_seed_box.text_submitted.connect(func(text: String) -> void:
		type_seed(text)
		_seed_box.release_focus())
	_seed_box.focus_exited.connect(func() -> void: type_seed(_seed_box.text))
	seed_row.add_child(_seed_box)
	TouchButton.make("+", func() -> void: set_map_seed(_seed + 1), seed_row)
	TouchButton.make("Random", func() -> void: set_map_seed(randi() % RANDOM_SEEDS), seed_row)
	_generate = TouchButton.make("Generate", func() -> void:
		type_seed(_seed_box.text)
		if _templates.selected >= 0:
			generate_requested.emit(_templates.get_selected_metadata(), _seed), box)
	_play = TouchButton.make("Play", func() -> void: play_requested.emit(), box)
	_play.disabled = true
	var look_row := HBoxContainer.new()
	box.add_child(look_row)
	_look = TouchButton.make("", func() -> void: look_requested.emit(not _is_strategic), look_row)
	_look.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid = TouchButton.make("", func() -> void: grid_requested.emit(not _has_grid), look_row)
	var saved_row := HBoxContainer.new()
	box.add_child(saved_row)
	_add_list(_saved, saved_row)
	_saved.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_open = TouchButton.make("Open", func() -> void: open_requested.emit(_saved.get_item_text(_saved.selected)), saved_row)
	var last_row := HBoxContainer.new()
	box.add_child(last_row)
	_save = TouchButton.make("Save", func() -> void: save_requested.emit(), last_row)
	_save.disabled = true
	_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TouchButton.make("Options", func() -> void: options_requested.emit(), last_row)
	TouchButton.make("Back to battle", func() -> void: back_requested.emit(), last_row)
	_add_text(_status, box)

	_info_column = HudColumn.new(true, RIGHT_WIDTH)
	add_child(_info_column)
	_add_text(_info, _info_column.panel)
	set_map_seed(_seed)
	set_saved(PackedStringArray())
	show_look(_is_strategic)
	show_grid(_has_grid)
	set_strategic_allowed(false)
	show_info(PackedStringArray())


## A press anywhere else takes the keyboard from the seed box: the buttons can't take it over, and the camera's keys (or
## the map under a phone's keyboard) are needed again. The number typed so far counts.
func _input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press == null or not press.pressed or not _seed_box.has_focus():
		return
	var at := (_seed_box.make_input_local(press) as InputEventMouseButton).position
	if not Rect2(Vector2.ZERO, _seed_box.size).has_point(at):
		_seed_box.release_focus()


## Id -> WorldTemplate; listed by name.
func set_templates(templates: Dictionary[StringName, WorldTemplate]) -> void:
	_templates.clear()
	var ids := templates.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return templates[a].name < templates[b].name)
	for id: StringName in ids:
		_templates.add_item("%s (%d players)" % [templates[id].name, templates[id].player_count()])
		_templates.set_item_metadata(-1, id)
	_generate.disabled = ids.is_empty()


func select_template(id: StringName) -> void:
	for i in _templates.item_count:
		if _templates.get_item_metadata(i) == id:
			_templates.select(i)


func map_seed() -> int:
	return _seed


func set_map_seed(value: int) -> void:
	_seed = value
	_seed_box.text = str(value)


## Takes over a typed seed; anything that is not a 64-bit whole number is put back to the last good one.
func type_seed(text: String) -> void:
	var typed := text.strip_edges()
	set_map_seed(typed.to_int() if JsonReader.is_int64_text(typed) else _seed)


## While a map is being made there is no second one.
func set_busy(busy: bool) -> void:
	_generate.disabled = busy
	_generate.text = "Generating…" if busy else "Generate"


## The button offers the look that is not on screen.
func show_look(strategic: bool) -> void:
	_is_strategic = strategic
	_look.text = "Close view" if strategic else "Strategic view"


## Without a map, or on a small one that fits on the screen up close, there is no strategic view.
func set_strategic_allowed(allowed: bool) -> void:
	_look.disabled = not allowed


func show_grid(on: bool) -> void:
	_has_grid = on
	_grid.text = "Grid: on" if on else "Grid: off"


func set_can_save(can_save: bool) -> void:
	_save.disabled = not can_save


## A map without start positions can only be looked at.
func set_can_play(can_play: bool) -> void:
	_play.disabled = not can_play


func set_saved(names: PackedStringArray) -> void:
	_saved.clear()
	for map_name in names:
		_saved.add_item(map_name)
	_saved.disabled = names.is_empty()
	_open.disabled = names.is_empty()
	if names.is_empty():
		_saved.text = "No saved maps"


func saved_names() -> PackedStringArray:
	var out := PackedStringArray()
	for i in _saved.item_count:
		out.append(_saved.get_item_text(i))
	return out


func select_saved(map_name: String) -> void:
	_saved.select(saved_names().find(map_name))


func show_status(text: String) -> void:
	_status.text = text


## What went wrong, one problem per line; a long list is cut short.
func show_errors(errors: PackedStringArray, intro := "") -> void:
	var lines := errors.slice(0, MAX_ERRORS)
	if errors.size() > MAX_ERRORS:
		lines.append("and %d more" % (errors.size() - MAX_ERRORS))
	show_status(intro + "\n".join(lines))


func status_text() -> String:
	return _status.text


## The first line is the title; without lines the panel is hidden.
func show_info(lines: PackedStringArray) -> void:
	_info.text = "\n".join(lines)
	_info_column.visible = not lines.is_empty()


func info_text() -> String:
	return _info.text


## What a map is and how fair it came out.
static func describe(map: AdventureMapDef, metrics: WorldMetrics) -> String:
	var lines := PackedStringArray([
		"%s · %d×%d · seed %d" % [map.name, map.size.x, map.size.y, map.seed],
		"%d regions, %d territories" % [map.regions.size(), map.territories.size()],
		"%d objects, %d guards" % [map.objects.size(), map.guards.size()],
		"File: %.1f KB" % (AdventureMapCodec.encode(map).size() / 1024.0),
	])
	if metrics.attempts > 0:
		lines.append("Attempts: %d" % metrics.attempts)
	lines.append("%s for the players. Differences: %s" % [
			"Fair" if metrics.within_tolerance else "Not fair", metrics.spread_text()])
	return "\n".join(lines)


func _add_list(list: OptionButton, parent: Container) -> void:
	list.custom_minimum_size = Vector2(0, HudColumn.TOUCH_HEIGHT)
	list.clip_text = true
	list.get_popup().add_theme_constant_override("v_separation", LIST_SPACING)
	parent.add_child(list)


func _add_text(label: Label, parent: Container) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	parent.add_child(label)
