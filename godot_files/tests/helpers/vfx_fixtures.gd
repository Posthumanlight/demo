class_name VfxFixtures
extends RefCounted
## Test-only VFX content built in code: a small piece scene and fast effect defs.


## A VfxPiece with "Sparks" (continuous CPUParticles3D, tinted), "Burst" (one-shot CPUParticles3D), "Core" (a
## mesh, tinted, hidden on stop) and "Flash" (a mesh faded on stop). The root is named `node_name`.
static func piece_scene(hold := 0.0, fade := 0.02, node_name := "Piece") -> PackedScene:
	var piece := VfxPiece.new()
	piece.name = node_name
	piece.hold_seconds = hold
	piece.fade_seconds = fade
	var sparks := CPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.amount = 4
	sparks.lifetime = 0.02
	_attach(piece, sparks)
	var burst := CPUParticles3D.new()
	burst.name = "Burst"
	burst.amount = 4
	burst.lifetime = 0.02
	burst.one_shot = true
	burst.explosiveness = 0.5
	_attach(piece, burst)
	_attach(piece, _mesh("Core"))
	_attach(piece, _mesh("Flash"))
	piece.tint_targets = [NodePath("Sparks"), NodePath("Core")]
	piece.hide_on_stop = [NodePath("Core")]
	piece.fade_on_stop = [NodePath("Flash")]
	var scene := PackedScene.new()
	scene.pack(piece)
	piece.free()
	return scene


## A VfxBeam with "Ray" (a mesh stretched along +Z, faded on stop) and "Embers" (box emitter spread along it).
static func beam_scene(hold := 0.02, fade := 0.02) -> PackedScene:
	var beam := VfxBeam.new()
	beam.name = "Beam"
	beam.hold_seconds = hold
	beam.fade_seconds = fade
	_attach(beam, _mesh("Ray"))
	var embers := CPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = 4
	embers.lifetime = 0.02
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_attach(beam, embers)
	beam.stretch_nodes = [NodePath("Ray")]
	beam.spread_emitters = [NodePath("Embers")]
	beam.fade_on_stop = [NodePath("Ray")]
	var scene := PackedScene.new()
	scene.pack(beam)
	beam.free()
	return scene


## A fast effect: travel clamps to 0.02..0.05 s. Phase roots are named Launch, Travel and Impact.
static func def(launch := true, travel := true, impact := true) -> VfxDef:
	var result := VfxDef.new()
	result.id = &"test_vfx"
	result.launch = piece_scene(0.0, 0.02, "Launch") if launch else null
	result.travel = piece_scene(0.0, 0.02, "Travel") if travel else null
	result.impact = piece_scene(0.0, 0.02, "Impact") if impact else null
	result.speed = 100.0
	result.min_travel_seconds = 0.02
	result.max_travel_seconds = 0.05
	return result


## Battle VFX over `host` with fast test defaults: ranged attacks shoot def() (Launch, Travel, Impact) and
## abilities without a visual of their own play a "Cell" piece per area cell. `ability_visuals` fill the catalog.
static func battle_vfx(host: Node3D, ability_visuals: Array = []) -> BattleVfx:
	var defaults := BattleVfxDefaults.new()
	defaults.attack = {UnitAction.ATTACK_RANGED: def()}
	defaults.ability = ability_visual(&"", null)
	return BattleVfx.create(host, AbilityVisualCatalog.from_defs(ability_visuals).value, defaults)


## An ability visual whose area cells play a "Cell" piece (held 0.02 s).
static func ability_visual(ability_id: StringName, vfx: VfxDef) -> AbilityVisualDef:
	var visual := AbilityVisualDef.new()
	visual.ability_id = ability_id
	visual.vfx = vfx
	visual.cell_piece = piece_scene(0.0, 0.02, "Cell")
	visual.cell_hold_seconds = 0.02
	return visual


static func _mesh(node_name: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	mesh.mesh = SphereMesh.new()
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = material
	return mesh


static func _attach(piece: Node3D, child: Node3D) -> void:
	piece.add_child(child)
	child.owner = piece
