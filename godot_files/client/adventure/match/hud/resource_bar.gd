class_name ResourceBar
extends PanelContainer
## The player's stock along the top of the match HUD, a ResourceChip per resource.

const GAP := 12

var _amounts: Dictionary[StringName, int] = {}
var _chips: Dictionary[StringName, ResourceChip] = {}
var _row := HBoxContainer.new()


func _init() -> void:
	add_theme_stylebox_override("panel", HudColumn.panel_style())
	_row.add_theme_constant_override("separation", GAP)
	add_child(_row)


func show_stock(player: AdventurePlayer, rules: AdventureRules) -> void:
	NodeChildren.clear(_row)
	_chips.clear()
	_amounts.clear()
	for def in rules.resources_in_order():
		_chips[def.id] = ResourceChip.create(def)
		_row.add_child(_chips[def.id])
		_set_amount(def.id, player.amount(def.id))


func shown_amount(resource: StringName) -> int:
	return _amounts.get(resource, 0)


func add(resource: StringName, amount: int) -> void:
	if _chips.has(resource):
		_set_amount(resource, shown_amount(resource) + amount)


func _set_amount(resource: StringName, amount: int) -> void:
	_amounts[resource] = amount
	_chips[resource].set_amount(amount)
