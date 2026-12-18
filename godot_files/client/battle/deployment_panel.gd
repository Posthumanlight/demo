class_name DeploymentPanel
extends VBoxContainer
## The HUD panel of turn 0 (docs/design/deployment.md): which side deploys, a hint and Ready. Built in code.
## It only emits signals; BattleSandbox wires them to the DeploymentController.

signal ready_pressed

## Touch target height (the same as SandboxHud.BUTTON_HEIGHT).
const BUTTON_HEIGHT := 52
const HINT := "Tap a unit of this side, then a highlighted cell to move it. Press Ready when done."

var _side_label: Label
var _ready_button: Button


func _init() -> void:
	var title := Label.new()
	title.text = "Deployment (turn 0)"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	_side_label = Label.new()
	add_child(_side_label)
	var hint := Label.new()
	hint.text = HINT
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(200, 0)
	hint.modulate = Color(1, 1, 1, 0.7)
	add_child(hint)
	_ready_button = Button.new()
	_ready_button.text = "Ready"
	_ready_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_ready_button.pressed.connect(func() -> void: ready_pressed.emit())
	add_child(_ready_button)


## Shows the side deploying now, in its colour.
func show_side(side: int, palette: SidePalette) -> void:
	_side_label.text = "Side %d deploys" % side
	_side_label.modulate = palette.color_for(side)
