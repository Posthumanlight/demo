class_name ChoiceScreen
extends InteractionScreen
## Cards side by side, of which the player takes one (docs/ui/match-screen.md §5). Subclasses say what there is to choose
## (`_choices`) and what the buttons say. While a choice is carried out the window is out of the way; then it shows the next
## choices, or closes if there are none. The def's text stands below the cards.

const GAP := 10
const HEADING_ALPHA := 0.7
## Cards can be taken only after so long: the second tap of a double tap would take one of the next cards, unseen.
const SETTLE_SECONDS := 0.3


class Choice:
	extends RefCounted
	## Choices with the same heading stand together; may be empty.
	var heading := ""
	var title := ""
	var text := ""
	## Null = `letters` on `color`.
	var icon: Texture2D
	var letters := ""
	var color := Color.WHITE
	var order: AdventureOrder


var _cards := HBoxContainer.new()
## When the cards on screen appeared, in milliseconds since the start.
var _shown_at := 0
var _note := _text("")


func setup(p_def: InteractionScreenDef, p_context: InteractionContext) -> void:
	super(p_def, p_context)
	if _choices().is_empty():
		close_text = "Close"


## Array of Choice, as things are now.
func _choices() -> Array:
	push_error("%s must override _choices()" % get_script().resource_path)
	assert(false)
	return []


func _button_text() -> String:
	return "Take"


func _fill(box: Container) -> void:
	_cards.add_theme_constant_override("separation", GAP)
	box.add_child(_cards)
	box.add_child(_note)


func _refresh() -> void:
	_shown_at = Time.get_ticks_msec()
	NodeChildren.clear(_cards)
	var group: HBoxContainer = null
	var heading := ""
	for choice: Choice in _choices():
		if group == null or choice.heading != heading:
			heading = choice.heading
			group = _add_group(heading)
		var picture := IconTile.create(choice.icon, choice.letters, choice.color, ChoiceCard.TILE)
		group.add_child(ChoiceCard.create(picture, choice.title, choice.text, _button_text(), _take.bind(choice.order)))
	_cards.visible = _cards.get_child_count() > 0
	_note.text = def.text.format(context.words())
	_note.visible = _note.text != ""


func _take(order: AdventureOrder) -> void:
	if Time.get_ticks_msec() - _shown_at < SETTLE_SECONDS * 1000.0:
		return
	visible = false
	var accepted := await _perform(order)
	visible = true
	if accepted and _choices().is_empty():
		close()


func _add_group(heading: String) -> HBoxContainer:
	var column := VBoxContainer.new()
	_cards.add_child(column)
	if heading != "":
		var label := Label.new()
		label.text = heading
		label.modulate.a = HEADING_ALPHA
		column.add_child(label)
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", GAP)
	group.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(group)
	return group
