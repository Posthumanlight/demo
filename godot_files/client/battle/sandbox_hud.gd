class_name SandboxHud
extends CanvasLayer
## Sandbox overlay. Left panel: selected-unit info, ZoC toggle, "active unit" button, status line (hints,
## attack preview, rejections) and the battle seed. Right panel: the turn order (round, who acts next,
## what the active unit has left), the End turn button and the battle result.
## Built in code; anchored to the top corners so it works on phone and desktop aspect ratios.

signal zoc_toggled(enabled: bool)
signal deselect_pressed
signal end_turn_pressed
## An ability button was pressed (the controller starts or cancels its targeting).
signal ability_pressed(ability_id: StringName)

const SHOWN_STATS: Array[StringName] = [
	StatIds.HP, StatIds.ATTACK, StatIds.DEFENCE, StatIds.ATTACK_RANGE, StatIds.SPEED, StatIds.MOVEMENT, StatIds.SIZE,
]
const HINT := "The active unit (gold) is selected. Tap a green cell to preview a move, tap it again to move " \
	+ "(once per turn). Tap an enemy to preview an attack, tap it again to attack (ends the turn). " \
	+ "Tap other units to inspect them."
## How many upcoming actors the order bar lists.
const ORDER_SHOWN := 8

var _info: Label
var _status: Label
var _seed: Label
var _round: Label
var _turn_status: Label
var _order_list: VBoxContainer
var _ability_row: VBoxContainer
var _ability_ids: Array[StringName] = []
var _end_turn: Button
var _result: Label
var _palette := SidePalette.new()


func _ready() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(12, 12)
	add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(260, 0)
	panel.add_child(box)

	_info = Label.new()
	box.add_child(_info)

	var zoc := CheckButton.new()
	zoc.text = "Show enemy ZoC"
	zoc.toggled.connect(func(on: bool) -> void: zoc_toggled.emit(on))
	box.add_child(zoc)

	var deselect := Button.new()
	deselect.text = "Active unit"
	deselect.custom_minimum_size = Vector2(0, 44)
	deselect.pressed.connect(func() -> void: deselect_pressed.emit())
	box.add_child(deselect)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(260, 0)
	box.add_child(_status)

	_seed = Label.new()
	_seed.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_seed)

	_build_turn_panel()
	show_unit(null)


func _build_turn_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -232
	panel.offset_right = -12
	panel.offset_top = 12
	add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(220, 0)
	panel.add_child(box)

	_round = Label.new()
	_round.text = "Battle not started"
	box.add_child(_round)
	_turn_status = Label.new()
	box.add_child(_turn_status)
	_ability_row = VBoxContainer.new()
	box.add_child(_ability_row)
	_order_list = VBoxContainer.new()
	box.add_child(_order_list)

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


## Side colours for the order bar (the same palette as the units on the board).
func set_side_palette(palette: SidePalette) -> void:
	_palette = palette


## Round, the actors still to act this round (active first) and what the active unit has left.
func show_turns(state: BattleState) -> void:
	var turns := state.turns
	_round.text = "Round %d" % turns.round_number if turns.has_started() else "Battle not started"
	for child in _order_list.get_children():
		child.queue_free()
	var shown := 0
	for id in turns.remaining():
		var actor := state.actor(id)
		if actor == null:
			continue
		var line := Label.new()
		var marker := "> " if turns.is_active(id) else "   "
		line.text = marker + describe_actor(actor)
		line.modulate = _palette.color_for(actor.side)
		_order_list.add_child(line)
		shown += 1
		if shown >= ORDER_SHOWN:
			break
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


## "Trooper x10  #3" for a unit, "[Cmd] Field Commander  #7" for a commander. Static so tests can check it.
static func describe_actor(actor: BattleActor) -> String:
	var unit := actor as BattleUnit
	if unit != null:
		return "%s x%d  #%d" % [unit.display_name(), unit.health.count, unit.id]
	return "[Cmd] %s  #%d" % [actor.display_name(), actor.id]


## The battle is over: winner banner, no more turns.
func show_outcome(outcome: BattleOutcome) -> void:
	_end_turn.disabled = true
	_result.visible = true
	_result.text = describe_outcome(outcome)
	_status.text = "Battle over."


## "Side 1 wins", "Sides 1 + 2 win" or "Draw". Static so tests can check the wording.
static func describe_outcome(outcome: BattleOutcome) -> String:
	if outcome.is_draw():
		return "Draw"
	var sides := PackedStringArray()
	for side in outcome.winner_sides:
		sides.append(str(side))
	if sides.size() == 1:
		return "Side %s wins" % sides[0]
	return "Sides %s win" % " + ".join(sides)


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
	lines.append("Tap again to confirm, or press the ability to cancel.")
	_status.text = "\n".join(lines)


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
