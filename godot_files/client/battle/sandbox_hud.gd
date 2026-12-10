class_name SandboxHud
extends CanvasLayer
## Sandbox overlay: selected-unit info, ZoC toggle, deselect button, status line (hints, attack preview,
## rejections) and the battle seed.
## Built in code; anchored to the top-left so it works on phone and desktop aspect ratios.

signal zoc_toggled(enabled: bool)
signal deselect_pressed

const SHOWN_STATS: Array[StringName] = [
	StatIds.HP, StatIds.ATTACK, StatIds.DEFENSE, StatIds.ATTACK_RANGE, StatIds.SPEED, StatIds.MOVEMENT, StatIds.SIZE,
]
const HINT := "Tap a unit to select it. Tap a green cell to preview the path, tap it again to move. " \
	+ "Tap an enemy to preview an attack, tap it again to attack."

var _info: Label
var _status: Label
var _seed: Label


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
	deselect.text = "Deselect"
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

	show_unit(null)


func show_unit(unit: BattleUnit) -> void:
	_status.text = HINT
	if unit == null:
		_info.text = "No unit selected"
		return
	var tags := ", ".join(PackedStringArray(unit.type.tags)) if not unit.type.tags.is_empty() else "-"
	var lines := PackedStringArray([
		"%s  #%d  (side %d)" % [unit.display_name(), unit.id, unit.side],
		"Creatures: %d   top HP: %d" % [unit.health.count, unit.health.top_hp],
	])
	for id in SHOWN_STATS:
		lines.append(_stat_line(unit, id))
	lines.append("Mode: %s" % unit.movement_mode())
	lines.append("Tags: %s" % tags)
	_info.text = "\n".join(lines)


## "Attack: 6" or, when modified, "Attack: 9 (base 6)". Names come from the stat catalog.
func _stat_line(unit: BattleUnit, id: StringName) -> String:
	var name := unit.stats.registry().def_of(id).display_name
	var value := unit.stats.value(id)
	var base := unit.stats.base(id)
	return "%s: %d" % [name, value] if value == base else "%s: %d (base %d)" % [name, value, base]


func show_message(text: String) -> void:
	_status.text = text


## Damage preview for a pending attack (attacks-and-damage.md §4.4).
func show_attack_preview(preview: DamagePreview) -> void:
	_status.text = describe_preview(preview) + "\nTap the enemy again to attack."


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
