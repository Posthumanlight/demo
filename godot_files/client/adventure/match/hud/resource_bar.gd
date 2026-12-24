class_name ResourceBar
extends PanelContainer
## The player's stock along the top of the match HUD: per resource a colour chip or its icon, its name and the amount. The
## colours and icons are those of the resource's pile on the map (MapMarkerTheme).

const THEME := preload("res://client/adventure/map_marker_theme.tres")
const CHIP := 14
const FONT_SIZE := 15
const GAP := 12
const PILE_KEY := "pile_%s"

var _amounts: Dictionary[StringName, int] = {}
var _labels: Dictionary[StringName, Label] = {}
var _row := HBoxContainer.new()


func _init() -> void:
	add_theme_stylebox_override("panel", HudColumn.panel_style())
	_row.add_theme_constant_override("separation", GAP)
	add_child(_row)


func show_stock(player: AdventurePlayer, rules: AdventureRules) -> void:
	NodeChildren.clear(_row)
	_labels.clear()
	_amounts.clear()
	for def in rules.resources_in_order():
		_add_resource(def)
		_set_amount(def.id, player.amount(def.id))


func shown_amount(resource: StringName) -> int:
	return _amounts.get(resource, 0)


func add(resource: StringName, amount: int) -> void:
	if _labels.has(resource):
		_set_amount(resource, shown_amount(resource) + amount)


func _set_amount(resource: StringName, amount: int) -> void:
	_amounts[resource] = amount
	_labels[resource].text = str(amount)


func _add_resource(def: GameResourceDef) -> void:
	var entry := HBoxContainer.new()
	entry.add_theme_constant_override("separation", 4)
	_row.add_child(entry)
	var style := THEME.style_for(StringName(PILE_KEY % def.id))
	if style.icon != null:
		var picture := TextureRect.new()
		picture.texture = style.icon
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.custom_minimum_size = Vector2(FONT_SIZE, FONT_SIZE) * 1.5
		picture.tooltip_text = def.display_name
		entry.add_child(picture)
	else:
		var chip := ColorRect.new()
		chip.color = style.color
		chip.custom_minimum_size = Vector2(CHIP, CHIP)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		entry.add_child(chip)
		entry.add_child(_label(def.display_name, 0.7))
	_labels[def.id] = _label("", 1.0)
	entry.add_child(_labels[def.id])


static func _label(text: String, strength: float) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate.a = strength
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	return label
