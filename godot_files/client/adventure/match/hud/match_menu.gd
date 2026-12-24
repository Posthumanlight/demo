class_name MatchMenu
extends ModalPanel
## The menu of a match: options and leaving. Choosing something closes it.

signal options_pressed
signal leave_pressed


static func open_over(parent: Node) -> MatchMenu:
	var menu := new()
	menu.title = "Menu"
	parent.add_child(menu)
	return menu


func _fill(box: Container) -> void:
	TouchButton.make("Options", _choose.bind(options_pressed), box)
	TouchButton.make("Leave match", _choose.bind(leave_pressed), box)


func _choose(choice: Signal) -> void:
	close()
	choice.emit()
