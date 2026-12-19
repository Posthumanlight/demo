class_name SandboxHud
extends CanvasLayer
## Sandbox overlay. Left panel: selected-unit info, ZoC toggle, "active unit" button, status line (hints,
## attack preview, rejections) and the battle seed. Right panel: the round, what the active unit has left,
## abilities, the End turn button and the battle result. Bottom centre, between the columns: the turn feed
## (TurnFeed, who acts this round). Built in code; anchored to the corners so it works on phone and desktop aspect
## ratios.

signal zoc_toggled(enabled: bool)
signal deselect_pressed
signal end_turn_pressed
## An ability button was pressed (the controller starts or cancels its targeting).
signal ability_pressed(ability_id: StringName)
## The Zones toggle changed: show or hide both alliances' deploy zones.
signal zones_toggled(enabled: bool)
## The Generate button: a battle on a new random map.
signal generate_requested(preset_id: StringName, seed: int, size_class: int)
## The Debug toggle (or F3) changed: true = the debug widgets are shown. ZoC and Zones are already off when hiding.
signal debug_toggled(on: bool)

const SHOWN_STATS: Array[StringName] = [
	StatIds.HP, StatIds.ATTACK, StatIds.DEFENCE, StatIds.ATTACK_RANGE, StatIds.SPEED, StatIds.MOVEMENT, StatIds.SIZE,
]
const HINT := "The active unit (gold) is selected. Tap a cell in the light outlined area around it to preview a " \
	+ "move, tap it again to move (once per turn). Tap an enemy to preview an attack, tap it again to attack (ends the turn). " \
	+ "Tap other units to inspect them."
## The tooltip's confirm hints after a tapped preview (a hovered one is confirmed by one click).
const TAP_AGAIN_ATTACK := "Tap again to attack"
const TAP_AGAIN_CONFIRM := "Tap again to confirm"
const PRESET_DIR := "res://data/mapgen/presets/"
## The size button's cycle: Auto (from the armies), then the generator's classes.
const SIZE_CYCLE: Array[int] = [MapSizeClass.AUTO, MapSizeClass.SMALL, MapSizeClass.MEDIUM, MapSizeClass.LARGE]
const SIZE_NAMES := {MapSizeClass.SMALL: "Small", MapSizeClass.MEDIUM: "Medium", MapSizeClass.LARGE: "Large"}
const BUTTON_HEIGHT := 52
## Width of the scrolling left column (the panel plus its scroll bar).
const LEFT_WIDTH := 290
## Width of the scrolling right column (round, VP and missions, abilities, End turn, turn 0's panel; the panel plus
## its scroll bar).
const RIGHT_WIDTH := 250
## Gap between the columns and the viewport edges.
const MARGIN := 12
## The column panels' background: dark and nearly opaque, so text reads over the ground.
const PANEL_COLOR := Color(0.07, 0.08, 0.10, 0.9)
const PANEL_RADIUS := 6
const PANEL_PADDING := 8

var _info: Label
var _status: Label
var _seed: Label
var _round: Label
var _turn_status: Label
## Who acts this round (docs/design/combat-ui.md §5): bottom centre, between the columns; hidden during turn 0.
var turn_feed: TurnFeed
var _ability_row: VBoxContainer
var _ability_ids: Array[StringName] = []
var _vp_button: Button
var _vp_breakdown: Label
## Side -> VP as shown now (the state's totals at the last refresh, then each scoring event's own total).
var _shown_vp: Dictionary = {}
var _toast: Label
var _toast_tween: Tween
var _missions_box: VBoxContainer
var _missions_list: VBoxContainer
var _end_turn: Button
var _result: Label
var _palette := SidePalette.new()
var _preset_button: Button
var _size_button: Button
var _seed_minus: Button
var _seed_plus: Button
var _seed_label: Label
var _generate_button: Button
var _zones_toggle: CheckButton
var _zoc_toggle: CheckButton
var _provenance: Label
## Presets by file name order: ids and display names.
var _preset_ids: Array[StringName] = []
var _preset_names: Dictionary[StringName, String] = {}
var _preset_index := 0
var _map_seed := 1
var _size_class := MapSizeClass.AUTO
## Turn 0's panel (docs/design/deployment.md), in the right column in place of the turn widgets while shown.
var deployment_panel: DeploymentPanel
## The round, order, abilities and End turn: hidden during turn 0.
var _turn_widgets: VBoxContainer
var _left_scroll: ScrollContainer
var _right_scroll: ScrollContainer
var _debug_toggle: DebugToggle
## The preview / rejection tooltip at the pointer (real combat UI, not debug).
var _tooltip: PointerTooltip
## Whether the debug widgets (DebugUi group) are shown; re-applied after every rebuild.
var _debug_shown := true


func _ready() -> void:
	_left_scroll = _add_column(false, LEFT_WIDTH)
	var panel := _left_scroll.get_child(0) as PanelContainer
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(260, 0)
	panel.add_child(box)

	_debug_toggle = DebugToggle.new()
	_debug_toggle.toggled_debug.connect(set_debug_shown)
	box.add_child(_debug_toggle)

	_info = Label.new()
	box.add_child(_info)

	_zoc_toggle = CheckButton.new()
	_zoc_toggle.text = "Show enemy ZoC"
	mark_debug(_zoc_toggle)
	_zoc_toggle.toggled.connect(func(on: bool) -> void: zoc_toggled.emit(on))
	box.add_child(_zoc_toggle)

	var deselect := Button.new()
	deselect.text = "Active unit"
	mark_debug(deselect)
	deselect.custom_minimum_size = Vector2(0, 44)
	deselect.pressed.connect(func() -> void: deselect_pressed.emit())
	box.add_child(deselect)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(260, 0)
	mark_debug(_status)
	box.add_child(_status)

	_seed = Label.new()
	_seed.modulate = Color(1, 1, 1, 0.6)
	mark_debug(_seed)
	box.add_child(_seed)

	_build_map_panel(box)
	_build_turn_panel()
	turn_feed = TurnFeed.new()
	turn_feed.name = "TurnFeed"
	turn_feed.set_panel_style(_panel_style())
	# Clear of both columns (a margin each side), a margin above the bottom.
	turn_feed.set_insets(2 * MARGIN + LEFT_WIDTH, 2 * MARGIN + RIGHT_WIDTH, MARGIN)
	add_child(turn_feed)
	_tooltip = PointerTooltip.new()
	_tooltip.set_panel_style(_panel_style())
	add_child(_tooltip)
	show_unit(null)
	get_viewport().size_changed.connect(_fit_columns)
	_fit_columns()


## A HUD column at the top left or top right: a panel in a vertical ScrollContainer (touch drag or wheel), so
## every button stays reachable on a short phone-landscape viewport. The column is only as tall as its content
## (at most the viewport minus the margins, _fit_columns), so taps on the board below the panel are not
## swallowed by an empty scroll area. Its panel is the scroll's only child.
func _add_column(on_right: bool, width: int) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if on_right:
		scroll.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		scroll.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		scroll.offset_left = -(MARGIN + width)
		scroll.offset_right = -MARGIN
	else:
		scroll.set_anchors_preset(Control.PRESET_TOP_LEFT)
		scroll.offset_left = MARGIN
		scroll.offset_right = MARGIN + width
	scroll.offset_top = MARGIN
	# Touch-first HUD: no keyboard focus anywhere in it, because the arrow keys pan the camera
	# (docs/design/camera.md). Recursive, so buttons added later are covered too.
	scroll.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	add_child(scroll)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	scroll.add_child(panel)
	panel.minimum_size_changed.connect(_fit_columns)
	return scroll


## The one background both columns use: dark, nearly opaque, rounded, with a little padding.
static func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(PANEL_RADIUS)
	style.set_content_margin_all(PANEL_PADDING)
	return style


## Puts a widget in the debug group and, when debug is hidden now, hides it (so widgets added later follow the state).
func mark_debug(node: Control) -> void:
	DebugUi.mark(node)
	if not _debug_shown:
		node.visible = false


func debug_shown() -> bool:
	return _debug_shown


## Shows or hides every debug widget. Hiding also switches the ZoC and Zones overlays off (showing does not bring
## them back); the columns shrink to what is left.
func set_debug_shown(on: bool) -> void:
	_debug_shown = on
	_debug_toggle.set_pressed_no_signal(on)
	_apply_debug()
	if not on:
		if _zoc_toggle.button_pressed:
			_zoc_toggle.set_pressed_no_signal(false)
			zoc_toggled.emit(false)
		if _zones_toggle.button_pressed:
			_zones_toggle.set_pressed_no_signal(false)
			zones_toggled.emit(false)
	debug_toggled.emit(on)


func _apply_debug() -> void:
	DebugUi.set_visible(get_tree(), _debug_shown)
	_fit_columns()


## Sizes both columns to their content's height, capped at the viewport height minus the top and bottom margins
## (beyond that a column scrolls). Runs on viewport resizes and when a panel's minimum size changes.
func _fit_columns() -> void:
	_fit_column(_left_scroll)
	_fit_column(_right_scroll)


func _fit_column(scroll: ScrollContainer) -> void:
	if scroll == null or scroll.get_child_count() == 0:
		return
	var content := scroll.get_child(0) as Control
	var available := get_viewport().get_visible_rect().size.y - 2 * MARGIN
	scroll.offset_bottom = MARGIN + minf(content.get_combined_minimum_size().y, maxf(available, 0.0))


## The map panel: preset cycle, size cycle, seed - / +, Generate, the Zones toggle and where the current map came from.
func _build_map_panel(box: VBoxContainer) -> void:
	_load_presets()
	var parent := box
	box = VBoxContainer.new()
	mark_debug(box)
	parent.add_child(box)
	box.add_child(HSeparator.new())
	_zones_toggle = CheckButton.new()
	_zones_toggle.text = "Zones"
	_zones_toggle.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_zones_toggle.toggled.connect(func(on: bool) -> void: zones_toggled.emit(on))
	box.add_child(_zones_toggle)
	_preset_button = Button.new()
	_preset_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_preset_button.pressed.connect(func() -> void:
		if not _preset_ids.is_empty():
			select_preset(_preset_ids[(_preset_index + 1) % _preset_ids.size()]))
	box.add_child(_preset_button)
	_size_button = Button.new()
	_size_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_size_button.pressed.connect(func() -> void:
		select_size(SIZE_CYCLE[(SIZE_CYCLE.find(_size_class) + 1) % SIZE_CYCLE.size()]))
	box.add_child(_size_button)
	var seed_row := HBoxContainer.new()
	box.add_child(seed_row)
	_seed_minus = _seed_button("-", -1, seed_row)
	_seed_label = Label.new()
	_seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_row.add_child(_seed_label)
	_seed_plus = _seed_button("+", 1, seed_row)
	_generate_button = Button.new()
	_generate_button.text = "Generate"
	_generate_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_generate_button.disabled = _preset_ids.is_empty()
	_generate_button.pressed.connect(func() -> void:
		if not _preset_ids.is_empty():
			generate_requested.emit(_preset_ids[_preset_index], _map_seed, _size_class))
	box.add_child(_generate_button)
	_provenance = Label.new()
	_provenance.text = "Hand-made map"
	_provenance.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_provenance)
	_refresh_map_panel()


func _seed_button(text: String, step: int, row: HBoxContainer) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(BUTTON_HEIGHT, BUTTON_HEIGHT)
	button.pressed.connect(func() -> void: set_map_seed(_map_seed + step))
	row.add_child(button)
	return button


## Presets in res://data/mapgen/presets/, sorted by file name.
func _load_presets() -> void:
	var files := PackedStringArray()
	for file in DirAccess.get_files_at(PRESET_DIR):
		files.append(file.trim_suffix(".remap"))
	files.sort()
	for file in files:
		if not file.ends_with(".tres"):
			continue
		var preset := load(PRESET_DIR + file) as MapGenPreset
		if preset != null:
			_preset_ids.append(preset.id)
			_preset_names[preset.id] = preset.display_name if preset.display_name != "" else String(preset.id)


func preset_ids() -> Array[StringName]:
	return _preset_ids


func select_preset(id: StringName) -> void:
	var index := _preset_ids.find(id)
	if index >= 0:
		_preset_index = index
		_refresh_map_panel()


func set_map_seed(value: int) -> void:
	_map_seed = maxi(value, 0)
	_refresh_map_panel()


## `MapSizeClass.AUTO` or a size class; anything else is ignored.
func select_size(cls: int) -> void:
	if SIZE_CYCLE.has(cls):
		_size_class = cls
		_refresh_map_panel()


func size_class() -> int:
	return _size_class


## "Auto", or e.g. "Medium 21×15" (dimensions from MapSizeClass). Static so tests can check it.
static func describe_size(cls: int) -> String:
	if not SIZE_NAMES.has(cls):
		return "Auto"
	var size := MapSizeClass.size_of(cls)
	return "%s %d×%d" % [SIZE_NAMES[cls], size.x, size.y]


func _refresh_map_panel() -> void:
	_seed_label.text = "Seed %d" % _map_seed
	_size_button.text = "Size: %s" % describe_size(_size_class)
	_preset_button.text = "Map: %s" % _preset_names[_preset_ids[_preset_index]] if not _preset_ids.is_empty() else "No presets"


## "chokepoints · 17×13 · seed 5 · v2", plus " (fallback)" when the generator gave up and used its safe map. `size` is
## the generated map's width and height. Static so tests can check it.
static func describe_map(preset_id: StringName, seed_value: int, version: int, used_fallback: bool,
		size: Vector2i) -> String:
	return "%s · %d×%d · seed %d · v%d%s" % [preset_id, size.x, size.y, seed_value, version,
			" (fallback)" if used_fallback else ""]


func show_provenance(text: String) -> void:
	_provenance.text = text


## Whether the Zones / ZoC overlay checkboxes are on (a battle controller created later picks them up).
func zones_shown() -> bool:
	return _zones_toggle.button_pressed


func zoc_shown() -> bool:
	return _zoc_toggle.button_pressed


## A restarted battle starts with the overlays off.
func reset_toggles() -> void:
	_zones_toggle.set_pressed_no_signal(false)
	_zoc_toggle.set_pressed_no_signal(false)
	_result.visible = false
	_apply_debug()


func _build_turn_panel() -> void:
	_right_scroll = _add_column(true, RIGHT_WIDTH)
	var panel := _right_scroll.get_child(0) as PanelContainer
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(220, 0)
	panel.add_child(column)
	deployment_panel = DeploymentPanel.new()
	deployment_panel.visible = false
	for widget in deployment_panel.debug_widgets():
		mark_debug(widget)
	column.add_child(deployment_panel)
	_turn_widgets = VBoxContainer.new()
	column.add_child(_turn_widgets)
	var box := _turn_widgets

	_round = Label.new()
	_round.text = "Battle not started"
	box.add_child(_round)
	_turn_status = Label.new()
	box.add_child(_turn_status)
	_vp_button = Button.new()
	_vp_button.custom_minimum_size = Vector2(0, 52)
	_vp_button.visible = false
	_vp_button.pressed.connect(func() -> void: _vp_breakdown.visible = not _vp_breakdown.visible)
	box.add_child(_vp_button)
	_vp_breakdown = Label.new()
	_vp_breakdown.visible = false
	box.add_child(_vp_breakdown)
	_toast = Label.new()
	_toast.modulate = Color(1.0, 0.85, 0.2)
	_toast.visible = false
	box.add_child(_toast)
	_missions_box = VBoxContainer.new()
	_missions_box.visible = false
	box.add_child(_missions_box)
	_missions_list = VBoxContainer.new()
	_missions_box.add_child(_missions_list)
	_ability_row = VBoxContainer.new()
	box.add_child(_ability_row)

	_end_turn = Button.new()
	_end_turn.text = "End turn"
	_end_turn.custom_minimum_size = Vector2(0, 52)
	_end_turn.disabled = true
	_end_turn.pressed.connect(func() -> void: end_turn_pressed.emit())
	box.add_child(_end_turn)

	_result = Label.new()
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result.add_theme_font_size_override("font_size", 22)
	_result.visible = false
	box.add_child(_result)


## Shows turn 0's panel instead of the turn widgets and the turn feed (or back).
func show_deployment(on: bool) -> void:
	deployment_panel.visible = on
	_turn_widgets.visible = not on
	turn_feed.visible = not on


## Side colours for the turn feed and the missions (the same palette as the units on the board).
func set_side_palette(palette: SidePalette) -> void:
	_palette = palette


## Round, the actors still to act this round (the turn feed, active first) and what the active unit has left.
func show_turns(state: BattleState) -> void:
	var turns := state.turns
	_round.text = "Round %d" % turns.round_number if turns.has_started() else "Battle not started"
	turn_feed.show_state(state, _palette)
	var running := turns.has_started() and not state.is_over()
	_end_turn.disabled = not running
	_turn_status.text = _turn_status_text(state) if running else ""


## The active actor's active abilities as buttons "<Name> (<cost>)", each at least 52 px tall for touch.
## A button is disabled when the ability can't be used now whatever it is aimed at: the sim's own checks
## (AbilityService.check_usable for the costs, TurnState.check_affordable for the action).
func show_abilities(actor: BattleActor, state: BattleState, services: BattleServices) -> void:
	var abilities: Array[AbilityDef] = []
	if actor != null and not state.is_over() and state.turns.has_started():
		for ability in actor.actor_type().abilities:
			if ability.is_active():
				abilities.append(ability)
	# The buttons are only rebuilt when the actor's abilities differ (a button may be mid-press).
	var ids: Array[StringName] = []
	for ability in abilities:
		ids.append(ability.id)
	if ids != _ability_ids:
		for child in _ability_row.get_children():
			_ability_row.remove_child(child)
			child.queue_free()
		_ability_ids = ids
		for ability in abilities:
			var button := Button.new()
			button.custom_minimum_size = Vector2(0, 52)
			button.tooltip_text = ability.description
			var id := ability.id
			button.pressed.connect(func() -> void: ability_pressed.emit(id))
			_ability_row.add_child(button)
	for i in abilities.size():
		var button := _ability_row.get_child(i) as Button
		button.text = "%s (%s)" % [abilities[i].display_name, describe_ability_cost(abilities[i])]
		button.disabled = not _usable_now(actor, abilities[i], state, services)


func _usable_now(actor: BattleActor, ability: AbilityDef, state: BattleState, services: BattleServices) -> bool:
	return services.abilities.check_usable(state, actor, ability).is_ok() \
		and state.turns.check_affordable(services.abilities.turn_cost(ability)).is_ok()


## What aiming an ability shows in the status line (touch has no tooltips): its name, description and how to
## aim. Static so tests can check the wording.
static func describe_aiming(ability: AbilityDef) -> String:
	var head := ability.display_name
	if ability.description != "":
		head += ": " + ability.description
	return "%s\nTap a target (tap the ability again to cancel)." % head


func show_ability_aiming(ability: AbilityDef) -> void:
	_status.text = describe_aiming(ability)


## "5 TP", "15 energy, cd 2" or "free" (no cost at all). Static so tests can check the wording.
static func describe_ability_cost(ability: AbilityDef) -> String:
	var parts := PackedStringArray()
	for cost in ability.costs:
		var pool := cost as PoolCost
		var cooldown := cost as CooldownCost
		if pool != null:
			var unit := "TP" if pool.pool == CommanderStatIds.TACTICS_POINTS else String(pool.pool)
			parts.append("%d %s" % [pool.amount, unit])
		elif cooldown != null:
			parts.append("cd %d" % cooldown.turns)
	return ", ".join(parts) if not parts.is_empty() else "free"


func _turn_status_text(state: BattleState) -> String:
	var commander := state.commander(state.turns.active_id())
	if commander != null:
		var tp := commander.tactics_points()
		return "Commander's turn: TP %d/%d" % [tp.current, tp.max_value(commander.stats)]
	var turns := state.turns
	return "Move: %s   Actions: %d/%d" % [
		"ready" if turns.can_move() else "used", maxi(turns.actions_allowed - turns.actions_used, 0), turns.actions_allowed]


## "Trooper x10  #3" for a unit, "[Cmd] Field Commander  #7" for a commander (the turn feed's wording, kept in
## TurnFeedModel). Static so tests can check it.
static func describe_actor(actor: BattleActor) -> String:
	return TurnFeedModel.describe_actor(actor)


## The battle is over: winner banner, no more turns.
func show_outcome(outcome: BattleOutcome, state: BattleState = null) -> void:
	_end_turn.disabled = true
	_result.visible = true
	_result.text = describe_outcome(outcome, state)
	_status.text = "Battle over."


## "Side 1 wins", "Sides 1 + 2 win" or "Draw". With a state that has VP play it adds how it ended (a win
## "by VP cap", "at the round limit", ", last alliance standing"; a draw "at the round limit",
## ", no alliance left standing") and a line with the final alliance VP. Static so tests can check the wording.
static func describe_outcome(outcome: BattleOutcome, state: BattleState = null) -> String:
	var text := "Draw"
	if not outcome.is_draw():
		var sides := PackedStringArray()
		for side in outcome.winner_sides:
			sides.append(str(side))
		text = "Side %s wins" % sides[0] if sides.size() == 1 else "Sides %s win" % " + ".join(sides)
	if state == null or not state.objectives.has_vp_play():
		return text
	match outcome.reason:
		BattleOutcome.REASON_VP_CAP:
			text += " by VP cap"
		BattleOutcome.REASON_ROUND_LIMIT:
			text += " at the round limit"
		BattleOutcome.REASON_LAST_ALLIANCE:
			text += ", no alliance left standing" if outcome.is_draw() else ", last alliance standing"
	return "%s\nVP: %s" % [text, _alliance_totals_text(state)]


## "10 · 0": one VP total per alliance (the alliance's sides summed), in alliance order.
static func _alliance_totals_text(state: BattleState, vp: Dictionary = {}) -> String:
	var totals := PackedStringArray()
	if vp.is_empty():
		for entry: Dictionary in state.objectives.alliance_totals(state.relations):
			totals.append(str(entry["vp"]))
	else:
		for group in state.relations.alliances():
			var sum := 0
			for side in group:
				sum += int(vp.get(side, 0))
			totals.append(str(sum))
	return " · ".join(totals)


## "VP 15 · 5 (cap 60, round 2/8)": the alliance totals, then the cap and the round when the scenario has them.
## `vp` (side -> VP) overrides the state's totals: the HUD passes the totals shown so far during playback.
static func describe_vp(state: BattleState, vp: Dictionary = {}) -> String:
	var objectives := state.objectives
	var extras := PackedStringArray()
	if objectives.vp_cap() > 0:
		extras.append("cap %d" % objectives.vp_cap())
	if objectives.round_limit() > 0 and state.turns.has_started():
		extras.append("round %d/%d" % [state.turns.round_number, objectives.round_limit()])
	var text := "VP " + _alliance_totals_text(state, vp)
	return text if extras.is_empty() else "%s (%s)" % [text, ", ".join(extras)]


## One line per side: "Side 1: 10 VP".
static func describe_vp_breakdown(state: BattleState, vp: Dictionary = {}) -> String:
	var lines := PackedStringArray()
	for side in state.relations.side_ids():
		lines.append("Side %d: %d VP" % [side, int(vp[side]) if vp.has(side) else state.objectives.side_vp(side)])
	return "\n".join(lines)


## The side's missions, one line each: its primary ("Primary: Take and hold (5 each)") then its hand
## ("Secure B (+15)"). Public information.
static func describe_missions(state: BattleState, side: int) -> PackedStringArray:
	var objectives := state.objectives
	var lines := PackedStringArray()
	var primary := objectives.primary(side)
	if primary != null:
		var def := objectives.def(primary.def_id)
		if def != null:
			lines.append("Primary: %s (%d each)" % [def.describe(primary.params), def.vp])
	for mission in objectives.hand(side):
		var def := objectives.def(mission.def_id)
		if def != null:
			lines.append("%s (+%d)" % [def.describe(mission.params), def.vp])
	return lines


## Refreshes the VP panel (alliance totals, per-side breakdown) and the active side's mission list. Hidden when
## the scenario has no objective play.
func show_objectives(state: BattleState) -> void:
	var on := state.objectives.has_vp_play()
	_vp_button.visible = on
	_missions_box.visible = on
	if not on:
		_vp_breakdown.visible = false
		return
	_shown_vp.clear()
	for side in state.relations.side_ids():
		_shown_vp[side] = state.objectives.side_vp(side)
	_render_vp(state)
	for child in _missions_list.get_children():
		child.queue_free()
	var side := _mission_side(state)
	for text in describe_missions(state, side):
		var line := Label.new()
		line.text = text
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(220, 0)
		line.modulate = _palette.color_for(side)
		_missions_list.add_child(line)


func _render_vp(state: BattleState) -> void:
	_vp_button.text = describe_vp(state, _shown_vp)
	_vp_breakdown.text = describe_vp_breakdown(state, _shown_vp)


## The side whose missions are listed: the active actor's, else the lowest side.
func _mission_side(state: BattleState) -> int:
	if state.turns.has_started():
		var actor := state.actor(state.turns.active_id())
		if actor != null:
			return actor.side
	var sides := state.relations.side_ids()
	return sides[0] if not sides.is_empty() else 0


## Hooks the HUD's reactions to the objective events. Playback runs after the state is final, so the VP panel
## follows each event's own totals (a per-side map seeded by show_objectives); the mission list is not re-read
## mid-playback: the refresh after the play (turn_changed) shows it.
func register_animations(player: BattleEventPlayer, state: BattleState) -> void:
	player.register(VictoryPointsScoredEvent.TYPE, func(event: VictoryPointsScoredEvent) -> void:
			_shown_vp[event.side] = event.side_total
			_render_vp(state)
			show_vp_toast(event))


## A short "+10 VP (side 1)" line that fades out.
func show_vp_toast(event: VictoryPointsScoredEvent) -> void:
	_toast.text = "+%d VP (side %d)" % [event.amount, event.side]
	_toast.modulate = Color(_palette.color_for(event.side), 1.0)
	_toast.visible = true
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.2)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)


func show_unit(unit: BattleUnit) -> void:
	_status.text = HINT
	if unit == null:
		_info.text = "No unit selected"
		return
	var lines := PackedStringArray([
		"%s  #%d  (side %d)" % [unit.display_name(), unit.id, unit.side],
		"Creatures: %d   top HP: %d" % [unit.health.count, unit.health.top_hp],
	])
	for id in SHOWN_STATS:
		lines.append(_stat_line(unit.stats, id))
	lines.append("Mode: %s" % unit.movement_mode())
	lines.append_array(_tag_and_ability_lines(unit.tags, unit.type.abilities))
	_info.text = "\n".join(lines)


## A commander's info: stats, Tactics Points, tags and abilities. Commanders take no orders from taps.
func show_commander(c: BattleCommander) -> void:
	_status.text = "Commander's turn: no move or attack. Tap End turn to pass. Tap units to inspect them."
	var lines := PackedStringArray(["%s  #%d  (side %d)" % [c.display_name(), c.id, c.side]])
	for id in CommanderStatIds.REQUIRED:
		lines.append(_stat_line(c.stats, id))
	var tp := c.tactics_points()
	lines.append("Tactics Points: %d/%d" % [tp.current, tp.max_value(c.stats)])
	lines.append_array(_tag_and_ability_lines(c.tags, c.type.abilities))
	_info.text = "\n".join(lines)


## "Tags: [Infantry] [Veteran]" and, when there are any, "Abilities: A, B". Shared by units and commanders.
func _tag_and_ability_lines(tags: ActorTags, abilities: Array[AbilityDef]) -> PackedStringArray:
	var tag_names := PackedStringArray()
	for tag in tags.effective(true):
		tag_names.append("[%s]" % tags.display_name(tag))
	var lines := PackedStringArray(["Tags: %s" % (" ".join(tag_names) if not tag_names.is_empty() else "-")])
	var ability_names := PackedStringArray()
	for ability in abilities:
		ability_names.append(ability.display_name)
	if not ability_names.is_empty():
		lines.append("Abilities: %s" % ", ".join(ability_names))
	return lines


## "Attack: 6" or, when modified, "Attack: 9 (base 6)". Names come from the stat catalog.
func _stat_line(stats: StatBlock, id: StringName) -> String:
	var name := stats.registry().def_of(id).display_name
	var value := stats.value(id)
	var base := stats.base(id)
	return "%s: %d" % [name, value] if value == base else "%s: %d (base %d)" % [name, value, base]


func show_message(text: String) -> void:
	_status.text = text


## Damage preview for a pending attack (attacks-and-damage.md §4.4), with what contributed to it (§4.5).
func show_attack_preview(preview: DamagePreview, attacker: BattleUnit) -> void:
	var lines := PackedStringArray([describe_preview(preview)])
	lines.append_array(describe_trace(preview.normal.trace, attacker))
	lines.append("Tap the enemy again to attack.")
	_status.text = "\n".join(lines)


## One line per contribution in a damage trace: modifiers and hooks (by source) and the defence step.
## E.g. "Anti-Infantry: +100 % attack", "Defence 2: 36 -> 35". Static so tests can check the wording.
static func describe_trace(trace: ValueTrace, attacker: BattleUnit) -> PackedStringArray:
	var lines := PackedStringArray()
	for e in trace.entries:
		var who := source_name(e.source, attacker)
		match e.step:
			&"add":
				lines.append("%s: %+d %s" % [who, e.value, e.stat])
			&"percent":
				lines.append("%s: %+d %% %s" % [who, e.value, e.stat])
			&"multiply":
				lines.append("%s: x%d %% %s" % [who, e.value, e.stat])
			&"set":
				lines.append("%s: %s = %d" % [who, e.stat, e.value])
			&"hook":
				lines.append("%s: %d -> %d damage" % [who, e.before, e.after])
			&"cancel":
				lines.append("%s: damage cancelled" % who)
			&"defence":
				if e.value > 0:
					lines.append("Defence %d: %d -> %d" % [e.value, e.before, e.after])
	return lines


## A readable name for a trace source: an ability's display name for "ability:<id>", else the id.
static func source_name(source: StringName, attacker: BattleUnit) -> String:
	var text := String(source)
	if text.begins_with("ability:") and attacker != null:
		var ability_id := StringName(text.trim_prefix("ability:"))
		for ability in attacker.type.abilities:
			if ability.id == ability_id:
				return ability.display_name
	return text


## Preview of a pending ability: one line per affected unit (damage preview when it deals damage).
func show_ability_preview(ability: AbilityDef, preview: AbilityPreview, state: BattleState) -> void:
	_status.text = "\n".join(describe_ability_preview(ability, preview, state))


## The ability preview's lines: one per affected unit (damage preview when it deals damage). Static so tests can
## check the wording.
static func describe_ability_preview(ability: AbilityDef, preview: AbilityPreview, state: BattleState) -> PackedStringArray:
	var lines := describe_ability_effect(ability, preview, state)
	lines.append("Tap again to confirm, or press the ability to cancel.")
	return lines


## What the ability would do: its name, then one line per affected unit (damage preview when it deals damage).
static func describe_ability_effect(ability: AbilityDef, preview: AbilityPreview, state: BattleState) -> PackedStringArray:
	var lines := PackedStringArray(["%s:" % ability.display_name])
	for id in preview.affected_ids:
		var unit := state.unit(id)
		if unit == null:
			unit = state.corpse(id)
		var who := "%s #%d" % [unit.display_name(), id] if unit != null else "#%d" % id
		var damage: DamagePreview = preview.damage.get(id)
		lines.append("%s: %s" % [who, describe_preview(damage) if damage != null else ability.display_name])
	if preview.affected_ids.is_empty():
		lines.append("No units affected.")
	return lines


## The tooltip's attack preview: damage and kills; a tapped (touch) preview adds how to confirm.
static func attack_tip_text(preview: DamagePreview, hovered: bool) -> String:
	var text := describe_preview(preview)
	return text if hovered else "%s\n%s" % [text, TAP_AGAIN_ATTACK]


## The tooltip's ability preview: what it would do; a tapped (touch) preview adds how to confirm.
static func ability_tip_text(ability: AbilityDef, preview: AbilityPreview, state: BattleState, hovered: bool) -> String:
	var lines := describe_ability_effect(ability, preview, state)
	if not hovered:
		lines.append(TAP_AGAIN_CONFIRM)
	return "\n".join(lines)


## The pointer tooltip with an attack / ability preview: at the cursor (following it) or pinned at `anchor`.
func show_preview_tip(text: String, anchor: Vector2, follow: bool) -> void:
	_tooltip.show_at(text, anchor, follow)


## A rejection at the tapped / hovered point, for a moment.
func show_rejection_tip(text: String, anchor: Vector2) -> void:
	_tooltip.flash(text, anchor)


func hide_tip() -> void:
	_tooltip.hide_tip()


func show_seed(random_seed: int) -> void:
	_seed.text = "Seed: %d" % random_seed


## E.g. "65 dmg, kills 5 of 8 | crit 20 %: 97 dmg, kills 8". Static so tests can check the wording.
static func describe_preview(p: DamagePreview) -> String:
	var normal := "%d dmg, kills %d of %d" % [p.normal.amount, p.kills_normal, p.target_count]
	var crit := "crit %d %%: %d dmg, kills %d" % [p.crit_chance, p.critical.amount, p.kills_critical]
	if p.crit_chance <= 0:
		return normal
	if p.crit_chance >= 100:
		return crit
	return "%s | %s" % [normal, crit]
