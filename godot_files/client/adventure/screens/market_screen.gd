class_name MarketScreen
extends InteractionScreen
## Trading (docs/ui/match-screen.md §5): what to give on the left, what to get on the right, how much below. The rates are
## TradeRate's; the trade itself is a TradeOrder.

const COLUMNS := 2
const BUTTON_WIDTH := 138
const STRIP_WIDTH := 6
## Icon files are much larger; a button would grow to their size.
const ICON_WIDTH := 24

var _give: StringName
var _want: StringName
## Resource id -> its button, per side.
var _give_buttons: Dictionary[StringName, Button] = {}
var _want_buttons: Dictionary[StringName, Button] = {}
var _rate := Label.new()
var _picker := AmountPicker.new()
var _result := Label.new()
var _trade: Button


func _fill(box: Container) -> void:
	var traded := context.state.rules.resources_in_order().filter(func(def: GameResourceDef) -> bool: return def.tradable)
	_give = traded[0].id
	_want = traded[1].id
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 24)
	box.add_child(sides)
	_add_side(sides, "You give", traded, _give_buttons, func(id: StringName) -> void: _choose(id, _want))
	_add_side(sides, "You get", traded, _want_buttons, func(id: StringName) -> void: _choose(_give, id))
	box.add_child(_rate)
	box.add_child(_picker)
	box.add_child(_result)
	_trade = TouchButton.solid(_add_button("Trade", _order), TouchButton.ACCENT)
	_picker.changed.connect(func(_lots: int) -> void: _show_amount())


func _refresh() -> void:
	var stock := context.state.player(context.player)
	for id in _give_buttons:
		_give_buttons[id].text = "%s  %d" % [context.state.rules.resource(id).display_name, stock.amount(id)]
		TouchButton.solid(_give_buttons[id], TouchButton.ACCENT if id == _give else TouchButton.IN_WINDOW)
		TouchButton.solid(_want_buttons[id], TouchButton.ACCENT if id == _want else TouchButton.IN_WINDOW)
	var rate := _current_rate()
	_rate.text = "%s for %s" % [_words(_give, rate.give_lot), _words(_want, rate.get_lot)]
	_picker.setup(stock.amount(_give) / rate.give_lot)
	_show_amount()


func _show_amount() -> void:
	var rate := _current_rate()
	var lots := _picker.value
	_trade.disabled = lots == 0
	if lots > 0:
		_result.text = "You give %s and get %s." % [_words(_give, rate.give_lot * lots), _words(_want, rate.get_lot * lots)]
	elif context.state.player(context.player).amount(_give) < rate.give_lot:
		_result.text = "Too little %s." % context.state.rules.resource(_give).display_name.to_lower()
	else:
		_result.text = "How much?"


## The same resource on both sides makes no sense: the other side then takes over what this one had.
func _choose(give: StringName, want: StringName) -> void:
	if give == want and give != _give:
		want = _give
	elif give == want:
		give = _want
	_give = give
	_want = want
	_picker.value = 0
	_refresh()


func _order() -> void:
	var order := TradeOrder.new(context.player, context.hero_id, context.object_id, _give, _want, _picker.value)
	if await _perform(order):
		_picker.value = 0


func _current_rate() -> TradeRate:
	var rules := context.state.rules
	var market := context.offer(TradeEffect) as TradeEffect
	return TradeRate.of(rules.resource(_give), rules.resource(_want), market.percent_for(context.hero()))


func _words(resource: StringName, amount: int) -> String:
	return ResourceText.list({resource: amount}, context.state.rules)


static func _add_side(sides: Container, heading: String, traded: Array, buttons: Dictionary[StringName, Button],
		chosen: Callable) -> void:
	var side := VBoxContainer.new()
	sides.add_child(side)
	var label := Label.new()
	label.text = heading
	side.add_child(label)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	side.add_child(grid)
	for def: GameResourceDef in traded:
		var button := TouchButton.make(def.display_name, chosen.bind(def.id), grid)
		button.custom_minimum_size.x = BUTTON_WIDTH
		buttons[def.id] = button
		var look := ResourceChip.look_of(def.id)
		button.icon = look.icon
		button.add_theme_constant_override("icon_max_width", ICON_WIDTH)
		if look.icon == null:
			var strip := ColorRect.new()
			strip.color = look.color
			strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			strip.set_anchors_preset(Control.PRESET_LEFT_WIDE)
			strip.offset_right = STRIP_WIDTH
			button.add_child(strip)
