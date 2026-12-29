class_name ArmyRow
extends HBoxContainer
## The places of a hero's army side by side, the free ones empty: in the HUD and where units are hired.

const PLACE_COLOR := Color(0.16, 0.17, 0.2)


func _init() -> void:
	show_army(HeroArmy.new(), null, null)


## `visuals` may be null: then initials instead of pictures.
func show_army(army: HeroArmy, rules: AdventureRules, visuals: UnitVisualCatalog) -> void:
	NodeChildren.clear(self)
	for stack in army.stacks:
		add_child(UnitBadge.create(rules.unit(stack.unit_id), visuals, stack.count))
	for i in range(army.stacks.size(), ArmyStack.MAX_STACKS):
		var place := Panel.new()
		place.custom_minimum_size = Vector2(UnitBadge.SIZE, UnitBadge.SIZE)
		place.add_theme_stylebox_override("panel", HudColumn.flat_box(PLACE_COLOR, 0))
		add_child(place)
