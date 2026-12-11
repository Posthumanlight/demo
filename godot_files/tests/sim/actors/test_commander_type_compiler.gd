extends GutTest
## Commander definitions compile with the shared actor compiler against the commander stat catalog
## (docs/design/commanders-in-battle.md, units-and-stats.md §4).

var commander_stats: StatRegistry
var unit_stats: StatRegistry
var tags: TagRegistry


func before_each() -> void:
	var r := StatRegistry.create(load(RulesData.DEFAULT_COMMANDER_CATALOG),
		CommanderStatIds.REQUIRED, CommanderStatIds.REQUIRED_POOLS)
	assert_true(r.is_ok(), str(r.errors))
	commander_stats = r.value
	unit_stats = StatFixtures.registry()
	tags = TagFixtures.registry()


func _compile(def: CommanderDef) -> SimResult:
	return ActorTypeCompiler.compile(def, commander_stats, tags, CommanderType.new(), "commander")


func _stat(t: ActorType, id: StringName) -> int:
	return t.base_stats[commander_stats.index_of(id)]


func _tags(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(list)
	return out


func test_commander_compiles_against_the_commander_catalog() -> void:
	var def := CommanderDef.create(&"general", {CommanderStatIds.MAGIC: 3,
		CommanderStatIds.MAX_TACTICS_POINTS: 12, CommanderStatIds.SPEED: 6})
	var r := _compile(def)
	assert_true(r.is_ok(), str(r.errors))
	var t: CommanderType = r.value
	assert_eq(t.id, &"general")
	assert_eq(t.display_name, "General")
	assert_same(t.definition, def)
	assert_eq(_stat(t, CommanderStatIds.MAGIC), 3)
	assert_eq(_stat(t, CommanderStatIds.MAX_TACTICS_POINTS), 12)
	assert_eq(_stat(t, CommanderStatIds.ATTACK), 0, "unlisted stat takes the default")


func test_variant_inherits_and_overrides() -> void:
	var parent := CommanderDef.create(&"field", {CommanderStatIds.MAGIC: 2, CommanderStatIds.SPEED: 6},
		_tags([&"human", &"veteran"]))
	var child := CommanderDef.create(&"scout", {CommanderStatIds.SPEED: 8}, _tags([&"cavalry"]), parent)
	child.tags_removed = _tags([&"veteran"])
	var r := _compile(child)
	assert_true(r.is_ok(), str(r.errors))
	var t: CommanderType = r.value
	assert_eq(_stat(t, CommanderStatIds.MAGIC), 2, "inherited")
	assert_eq(_stat(t, CommanderStatIds.SPEED), 8, "own override")
	assert_eq(t.tags, _tags([&"cavalry", &"human"]), "added, removed and sorted")
	assert_true(t.has_tag(&"human"))
	assert_false(t.has_tag(&"veteran"))


func test_unit_stat_on_a_commander_is_rejected() -> void:
	var r := _compile(CommanderDef.create(&"c", {StatIds.HP: 5}))
	assert_false(r.is_ok())
	assert_has(r.errors, "commander 'c': unknown stat 'hp'")


func test_commander_stat_on_a_unit_is_rejected() -> void:
	var r := UnitTypeCompiler.compile(UnitDef.create(&"u", {CommanderStatIds.MAGIC: 1}), unit_stats, tags)
	assert_false(r.is_ok())
	assert_has(r.errors, "unit 'u': unknown stat 'magic'")


func test_parent_of_another_kind_is_rejected() -> void:
	var def := CommanderDef.create(&"c")
	def.parent = UnitDef.create(&"u")
	var r := _compile(def)
	assert_false(r.is_ok())
	assert_has(r.errors, "commander 'c': parent 'u' is not a commander")


func test_passive_with_commander_stats_validates_only_for_commanders() -> void:
	var reserves := AbilityDef.create(&"reserves",
		[StatModifierDef.create(CommanderStatIds.MAX_TACTICS_POINTS, StatModifier.Kind.ADD, 5)])
	var commander := CommanderDef.create(&"c")
	commander.abilities = [reserves]
	var r := _compile(commander)
	assert_true(r.is_ok(), str(r.errors))
	assert_eq((r.value as CommanderType).abilities.size(), 1)
	var unit := UnitDef.create(&"u")
	unit.abilities = [reserves]
	var bad := UnitTypeCompiler.compile(unit, unit_stats, tags)
	assert_false(bad.is_ok())
	assert_string_contains("\n".join(bad.errors), "max_tactics_points")


func test_registry_compiles_each_commander_once() -> void:
	var registry := ActorTypeRegistry.new(commander_stats, tags, _compile_commander)
	var def := CommanderDef.create(&"c", {CommanderStatIds.SPEED: 5})
	var first: SimResult = registry.get_type(def)
	assert_true(first.is_ok(), str(first.errors))
	assert_same(registry.get_type(def).value, first.value)


static func _compile_commander(def: ActorDef, stats: StatRegistry, tag_registry: TagRegistry) -> SimResult:
	return ActorTypeCompiler.compile(def, stats, tag_registry, CommanderType.new(), "commander")
