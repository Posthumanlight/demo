class_name ResourceChip
extends HBoxContainer
## A resource and an amount of it: its icon, or a colour and its name as long as there is none. Colours and icons are those of the
## resource's pile on the map (MapMarkerTheme).

const THEME := preload("res://client/adventure/map_marker_theme.tres")
const PILE_KEY := "pile_%s"
const CHIP := 14
const FONT_SIZE := 15
const NAME_ALPHA := 0.7
const TOO_MUCH := Color(1.0, 0.5, 0.45)

var _amount := _label("")


static func create(def: GameResourceDef) -> ResourceChip:
	var chip := new()
	chip.add_theme_constant_override("separation", 4)
	var look := look_of(def.id)
	if look.icon != null:
		var picture := IconTile.picture(look.icon, FONT_SIZE * 1.5)
		picture.mouse_filter = Control.MOUSE_FILTER_PASS
		picture.tooltip_text = def.display_name
		chip.add_child(picture)
	else:
		var color := ColorRect.new()
		color.color = look.color
		color.custom_minimum_size = Vector2(CHIP, CHIP)
		color.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.add_child(color)
		var name_label := _label(def.display_name)
		name_label.modulate.a = NAME_ALPHA
		chip.add_child(name_label)
	chip.add_child(chip._amount)
	return chip


## Icon and colour of a resource.
static func look_of(resource: StringName) -> MapMarkerStyle:
	return THEME.style_for(StringName(PILE_KEY % resource))


## `affordable`: false marks it as more than there is.
func set_amount(amount: int, affordable := true) -> void:
	_amount.text = str(amount)
	_amount.modulate = Color.WHITE if affordable else TOO_MUCH


func amount_color() -> Color:
	return _amount.modulate


static func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	return label
