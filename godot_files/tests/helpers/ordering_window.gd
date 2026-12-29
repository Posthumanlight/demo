class_name OrderingWindow
extends InteractionScreen
## A window with one button that gives an order (test-only): what every real window does, without its looks.

## Callable(context: InteractionContext) -> AdventureOrder.
static var order: Callable
## Results of all orders given.
static var results: Array[bool] = []


## The shipped windows with this one at the market.
static func screens() -> InteractionScreens:
	results.clear()
	var window := new()
	var scene := PackedScene.new()
	scene.pack(window)
	window.free()
	var defs: Array = []
	for path in ContentIndex.files(InteractionScreens.DEFS_ROOT):
		var def: InteractionScreenDef = load(path)
		if def.id == &"market":
			def = def.duplicate()
			def.scene = scene
		defs.append(def)
	return InteractionScreens.from_defs(defs).value


func _fill(box: Container) -> void:
	TouchButton.make("Order", _give, box)


func _give() -> void:
	results.append(await _perform(order.call(context)))
