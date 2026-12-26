extends SceneTree
## Measures a unit's model for melee contact and prints the blocks to paste into its visual (docs/art/unit-models.md,
## Melee contact): the body's hit shapes, and the attack clip's strikes. Headless:
##   godot --headless --path godot_files -s res://tools/measure_unit_contact.gd -- --unit=assassin [--action=attack]
##       [--weapon-bone=<bone>] [--option=<n>]
## `--option`: with several melee clips (UnitVisualDef.attack_steps), which one: 0 = the one in `clips`.
## `--weapon-bone`: for a weapon that is part of the body's mesh, the bone that holds it. Weapons on bone attachments
## are found by themselves. The strikes are a suggestion (where the weapon's reach peaks): check them against the table.

const TABLE_ROWS := 32


func _initialize() -> void:
	var args := _args()
	var visuals: Dictionary = ContentIndex.paths_by_stem(UnitVisualCatalog.VISUALS_ROOT).value
	var id := StringName(args.get("unit", ""))
	if not visuals.has(id):
		printerr("usage: -- --unit=<id> (have: %s)" % ", ".join(visuals.keys()))
		quit(1)
		return
	_measure.call_deferred(load(visuals[id]), StringName(args.get("action", "attack")), String(args.get("weapon-bone", "")),
		int(args.get("option", "0")))


func _measure(visual: UnitVisualDef, action: StringName, weapon_bone: String, option: int) -> void:
	var measurer := ContactMeasurer.open(visual, root)
	print("\nheight %.3f model units, %.2f on the board (x%.3f)" % [measurer.height, visual.height, measurer.board_scale()])
	_print_body(measurer.measure_body(visual.clips[UnitAction.IDLE]))
	var spec: ClipSpec = UnitAction.lookup(visual.clips, action)
	if option > 0 and option <= visual.attack_steps.size():
		spec = visual.attack_steps[option - 1]
	if spec == null or measurer.reach_curves(spec, weapon_bone).is_empty():
		print("\nno weapon found (bone attachments, or --weapon-bone): no strikes")
	else:
		_print_reach(measurer, spec, weapon_bone)
		_print_strikes(measurer.suggest_strikes(spec, weapon_bone), measurer.board_scale())
	measurer.model.free()
	quit()


func _print_body(body: HurtBody) -> void:
	print("\n[sub_resource type=\"Resource\" id=\"hurt_body\"]\nscript = ExtResource(\"<hurt_body.gd>\")")
	print("bones = %s" % var_to_str(body.bones))
	print("from = PackedVector3Array(%s)" % ", ".join(Array(body.from).map(_numbers)))
	print("to = PackedVector3Array(%s)" % ", ".join(Array(body.to).map(_numbers)))
	print("radii = PackedFloat32Array(%s)" % ", ".join(Array(body.radii).map(_number)))


func _print_reach(measurer: ContactMeasurer, spec: ClipSpec, weapon_bone: String) -> void:
	var curves := measurer.reach_curves(spec, weapon_bone)
	print("\nreach of each weapon in front of the unit, board metres\nshare")
	var last := curves[0].size() - 1
	for row in TABLE_ROWS + 1:
		var i := roundi(float(row) * last / TABLE_ROWS)
		var line := "%.3f" % (float(i) / last)
		for curve in curves:
			line += "  %5.2f" % (curve[i] * measurer.board_scale())
		print(line)


func _print_strikes(strikes: Array[StrikeMark], board_scale: float) -> void:
	for i in strikes.size():
		var mark := strikes[i]
		print("\n[sub_resource type=\"Resource\" id=\"strike_%d\"]\nscript = ExtResource(\"<strike_mark.gd>\")" % (i + 1))
		print("at = %s\nbase = Vector3(%s)\ntip = Vector3(%s)" % [_number(mark.at), _numbers(mark.base), _numbers(mark.tip)])
		print("; on the board: reach %.2f m, height %.2f m" % [Vector2(mark.tip.x, mark.tip.z).length() * board_scale,
			mark.tip.y * board_scale])


## A measured value with its three meaningful decimals (32-bit floats print with noise).
static func _number(value: float) -> String:
	return String.num(value, 3)


static func _numbers(at: Vector3) -> String:
	return "%s, %s, %s" % [_number(at.x), _number(at.y), _number(at.z)]


func _args() -> Dictionary:
	var result := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		result[parts[0]] = parts[1] if parts.size() > 1 else "true"
	return result
