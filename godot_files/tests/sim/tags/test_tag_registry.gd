extends GutTest
## Effective tag sets: the transitive closure under `grants` (docs/design/tags.md §2).

var registry: TagRegistry


func before_each() -> void:
	registry = TagFixtures.registry()


func _tags(list: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(list)
	return out


func test_tag_without_grants_is_itself() -> void:
	assert_eq(registry.expand(_tags([&"cavalry"])), _tags([&"cavalry"]))


func test_grants_are_added() -> void:
	assert_eq(registry.expand(_tags([&"space_marine"])), _tags([&"human", &"infantry", &"space_marine"]))


func test_grants_are_transitive() -> void:
	var defs: Array[TagDef] = []
	for id in CombatTags.REQUIRED:
		defs.append(TagDef.create(id))
	defs.append(TagDef.create(&"titan", [&"walker"]))
	defs.append(TagDef.create(&"walker", [&"vehicle"]))
	defs.append(TagDef.create(&"vehicle"))
	var chain: TagRegistry = TagRegistry.create(TagCatalog.create(defs)).value
	assert_eq(chain.expand(_tags([&"titan"])), _tags([&"titan", &"vehicle", &"walker"]))


func test_shared_grants_appear_once_and_sorted() -> void:
	var result := registry.expand(_tags([&"walker", &"space_marine", &"infantry"]))
	assert_eq(result, _tags([&"human", &"infantry", &"space_marine", &"vehicle", &"walker"]))


func test_unknown_tags_are_reported() -> void:
	assert_eq(registry.unknown(_tags([&"human", &"dragon"])), _tags([&"dragon"]))
	assert_false(registry.has(&"dragon"))
	assert_true(registry.has(&"human"))


func test_shipped_titan_is_a_towering_walker_and_a_vehicle() -> void:
	var shipped := RulesData.load_default().tags
	assert_eq(shipped.expand(_tags([&"titan"])), _tags([&"always_visible", &"ignores_line_of_sight", &"titan",
		&"towering", &"vehicle", &"walker"]))
	assert_eq(shipped.expand(_tags([&"aircraft"])), _tags([&"aircraft", &"vehicle"]))
