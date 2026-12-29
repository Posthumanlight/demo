class_name HireScreen
extends InteractionScreen
## Hiring at a mercenary camp (docs/ui/match-screen.md §5): a row per unit type with how many are left, the price and how many to
## hire; they share one purse and the free places of the army. Offers and prices are HireOffers'; every row hires with an order of
## its own.

const PICTURE := 52
const INFO_WIDTH := 190


class Row:
	extends RefCounted
	var unit_id: StringName
	var info := Label.new()
	var picker := AmountPicker.new()


## Array of Row.
var _rows := []
var _army := ArmyRow.new()
var _total := Label.new()
var _hire: Button


func _fill(box: Container) -> void:
	var days := context.state.days_to_new_week()
	var until := Label.new()
	until.text = "New offer tomorrow" if days == 1 else "New offer in %d days" % days
	box.add_child(until)
	for stack in HireOffers.of(context.state, context.object_id):
		_add_row(box, stack.unit_id)
	box.add_child(_army)
	box.add_child(_total)
	_hire = TouchButton.solid(_add_button("Hire", order_chosen), TouchButton.ACCENT)


func _refresh() -> void:
	var gold := context.state.player(context.player).amount(AdventureRules.GOLD)
	for row: Row in _rows:
		var left := HireOffers.left(context.state, context.object_id, row.unit_id)
		var price := HireOffers.price(context.state.rules, context.hero(), row.unit_id)
		var has_room := _army_with_the_others(row).has_room(row.unit_id, 1)
		row.picker.setup(mini(left, (gold - _cost(row)) / price) if has_room else 0)
		if left == 0:
			row.info.text = "Hired out"
		elif not has_room:
			row.info.text = RejectionText.for_code(OrderResult.Code.ARMY_FULL)
		else:
			row.info.text = "%d left, %d gold each" % [left, price]
	_army.show_army(context.hero().army, context.state.rules, context.unit_visuals)
	_total.text = "%d of %d gold" % [_cost(null), gold]
	_hire.disabled = _cost(null) == 0


## How many of a unit type are chosen; null if it isn't on offer.
func picker(unit_id: StringName) -> AmountPicker:
	for row: Row in _rows:
		if row.unit_id == unit_id:
			return row.picker
	return null


func _add_row(box: Container, unit_id: StringName) -> void:
	var type := context.state.rules.unit(unit_id)
	var row := Row.new()
	row.unit_id = unit_id
	_rows.append(row)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", SPACING)
	box.add_child(line)
	line.add_child(UnitBadge.create(type, context.unit_visuals, 0, PICTURE))
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = INFO_WIDTH
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(words)
	var unit_name := Label.new()
	unit_name.text = type.display_name
	words.add_child(unit_name)
	row.info.modulate.a = 0.8
	words.add_child(row.info)
	row.picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(row.picker)
	row.picker.changed.connect(func(_count: int) -> void: _refresh())


## What the chosen units cost together, without those of one row.
func _cost(without: Row) -> int:
	var sum := 0
	for row: Row in _rows:
		if row != without:
			sum += row.picker.value * HireOffers.price(context.state.rules, context.hero(), row.unit_id)
	return sum


## The hero's army as it would be with the units chosen in the other rows.
func _army_with_the_others(row: Row) -> HeroArmy:
	var out := HeroArmy.new()
	for stack in context.hero().army.stacks:
		out.add(stack.unit_id, stack.count)
	for other: Row in _rows:
		if other != row and other.picker.value > 0:
			out.add(other.unit_id, other.picker.value)
	return out


## Hires what is chosen, row by row.
func order_chosen() -> void:
	for row: Row in _rows:
		var count := row.picker.value
		if count > 0:
			row.picker.value = 0
			if not await _perform(HireOrder.new(context.player, context.hero_id, context.object_id, row.unit_id, count)):
				return
