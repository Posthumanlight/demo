class_name InteractionScreens
extends RefCounted
## Every window of the adventure map, by id. Created once in a composition root (load_default) and passed in.

const DEFS_ROOT := "res://client/adventure/screens/defs/"

var _by_id: Dictionary[StringName, InteractionScreenDef] = {}


## Fails when two defs have the same id.
static func from_defs(defs: Array) -> SimResult:
	var indexed := IdCatalog.build(defs, &"id", "windows")
	if not indexed.is_ok():
		return indexed
	var screens := new()
	screens._by_id.assign(indexed.value)
	return SimResult.ok(screens)


## The shipped windows. Invalid shipped data is a programming error (covered by tests).
static func load_default() -> InteractionScreens:
	var defs: Array = []
	for path in ContentIndex.files(DEFS_ROOT):
		defs.append(load(path))
	var result := from_defs(defs)
	if not result.is_ok():
		push_error("invalid shipped windows: %s" % [result.errors])
		return null
	return result.value


func ids() -> Array[StringName]:
	return _by_id.keys()


## Null for an unknown window.
func def_of(id: StringName) -> InteractionScreenDef:
	return _by_id.get(id)


## Opens a window over `parent`; await its `closed`. An unknown one gets a placeholder named after the object.
func open(parent: Node, id: StringName, context: InteractionContext) -> InteractionScreen:
	var def := def_of(id)
	if def == null:
		def = InteractionScreenDef.new()
		def.title = "{object}"
		def.text = "There is nothing to do here yet."
	var screen: InteractionScreen = def.scene.instantiate() if def.scene != null else InteractionScreen.new()
	screen.setup(def, context)
	parent.add_child(screen)
	return screen
