class_name AmountPicker
extends HBoxContainer
## Choosing an amount with a finger: a slider between a minus and a plus button, Max, and the number. Never outside 0..maximum.

## Not when `setup` leaves the amount as it is.
signal changed(value: int)

const SLIDER_WIDTH := 150
const NUMBER_WIDTH := 58
const SIGN_FONT_SIZE := 24

var value := 0:
	set(wanted):
		var before := value
		value = clampi(wanted, 0, _maximum)
		_show()
		if value != before:
			changed.emit(value)

var _maximum := 0
var _less: Button
var _more: Button
var _all: Button
var _slider := HSlider.new()
var _number := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_less = _button("-", func() -> void: value -= 1)
	_less.add_theme_font_size_override("font_size", SIGN_FONT_SIZE)
	_slider.custom_minimum_size = Vector2(SLIDER_WIDTH, HudColumn.TOUCH_HEIGHT)
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.step = 1.0
	_slider.scrollable = false
	_slider.value_changed.connect(func(moved: float) -> void: value = roundi(moved))
	add_child(_slider)
	_more = _button("+", func() -> void: value += 1)
	_more.add_theme_font_size_override("font_size", SIGN_FONT_SIZE)
	_all = _button("Max", func() -> void: value = _maximum)
	_number.custom_minimum_size.x = NUMBER_WIDTH
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_number)
	_show()


## A smaller maximum pulls the amount down.
func setup(maximum: int) -> void:
	_maximum = maxi(0, maximum)
	value = value


func _button(text: String, pressed: Callable) -> Button:
	return TouchButton.solid(TouchButton.make(text, pressed, self), TouchButton.IN_WINDOW)


func _show() -> void:
	_less.disabled = value <= 0
	_more.disabled = value >= _maximum
	_all.disabled = value >= _maximum
	_slider.editable = _maximum > 0
	# An empty range would put the handle anywhere.
	_slider.max_value = maxi(1, _maximum)
	_slider.set_value_no_signal(value)
	_number.text = str(value)
