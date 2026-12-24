class_name InteractionScreen
extends ModalPanel
## A window on the adventure map. As it is, it shows the title and text of its def: the placeholder until a place has a screen of
## its own. Real screens extend it and override `_fill`.

var def: InteractionScreenDef
var context: InteractionContext


## Call it before the window enters the tree.
func setup(p_def: InteractionScreenDef, p_context: InteractionContext) -> void:
	def = p_def
	context = p_context
	title = def.title.format(context.words())


func _fill(box: Container) -> void:
	if def != null:
		box.add_child(_text(def.text.format(context.words())))
