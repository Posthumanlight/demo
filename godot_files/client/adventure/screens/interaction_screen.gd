class_name InteractionScreen
extends ModalPanel
## A window on the adventure map. As it is, it shows the title and text of its def: the placeholder until a place has a screen of
## its own. Real screens extend it, override `_fill` and `_refresh`, and give orders with `_perform`; they change nothing themselves.

const REFUSAL_COLOR := Color(1.0, 0.6, 0.5)

var def: InteractionScreenDef
var context: InteractionContext

## Why the last order was refused.
var _refusal := Label.new()
## While an order is being shown.
var _acting := false


## Call it before the window enters the tree.
func setup(p_def: InteractionScreenDef, p_context: InteractionContext) -> void:
	def = p_def
	context = p_context
	title = def.title.format(context.words())
	close_text = def.close_text


func _init() -> void:
	super()
	_refusal.modulate = REFUSAL_COLOR
	_refusal.visible = false
	_box.add_child(_refusal)


func _ready() -> void:
	super()
	_box.move_child(_refusal, _buttons.get_index() - 1)
	_refresh()


func _fill(box: Container) -> void:
	if def != null:
		box.add_child(_text(def.text.format(context.words())))


## Shows the state as it is now: at the start and after every order.
func _refresh() -> void:
	pass


## Gives an order and waits until all that came of it was shown. Meanwhile the window can neither be used nor closed. True if the
## order was accepted; if not, the window says why.
func _perform(order: AdventureOrder) -> bool:
	if _acting:
		return false
	_set_acting(true)
	var result: AdventureOrderResult = await context.perform.call(order)
	_set_acting(false)
	_refusal.visible = not result.is_ok()
	_refusal.text = "" if result.is_ok() else RejectionText.for_code(result.code)
	_refresh()
	return result.is_ok()


## Close, Esc and everybody else who wants the window gone.
func close() -> void:
	if not _acting:
		super()


func _set_acting(on: bool) -> void:
	_acting = on
	frame().mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if on else Control.MOUSE_BEHAVIOR_INHERITED


## While an order is being shown.
func is_acting() -> bool:
	return _acting
