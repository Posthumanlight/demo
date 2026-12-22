extends GutTest
## Map object definitions (items-and-map-sites.md §2-§4).

const RESOURCES: Array[StringName] = [&"gold", &"manpower"]


func _object(category: MapObjectDef.Category, size: Vector2i, entrance: Vector2i) -> MapObjectDef:
	var def := MapObjectDef.new()
	def.id = &"thing"
	def.display_name = "Thing"
	def.category = category
	def.size = size
	def.entrance = entrance
	def.value = 100
	return def


func _income(resource: StringName, amount: int) -> DailyIncomeEffect:
	var effect := DailyIncomeEffect.new()
	effect.resource = resource
	effect.amount = amount
	return effect


func test_city_footprint_and_entrance() -> void:
	var city := _object(MapObjectDef.Category.CITY, Vector2i(3, 3), Vector2i(1, 3))
	assert_eq(city.footprint(Vector2i(4, 2)), [
		Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2),
		Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3),
		Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4)] as Array[Vector2i])
	assert_eq(city.entrance_cell(Vector2i(4, 2)), Vector2i(5, 5))
	assert_true(city.is_node())
	assert_true(city.is_solid())


func test_solid_entrance_must_touch_the_footprint() -> void:
	var category := MapObjectDef.Category.BUILDING
	assert_eq(_object(category, Vector2i(2, 1), Vector2i(1, 1)).validate(RESOURCES), PackedStringArray())
	for entrance: Vector2i in [Vector2i(0, 0), Vector2i(1, 2), Vector2i(3, 0)]:
		var errors := _object(category, Vector2i(2, 1), entrance).validate(RESOURCES)
		assert_eq(errors, PackedStringArray(["object 'thing': the entrance must be next to the footprint"]),
				"entrance %s" % entrance)


func test_pickup_entrance_is_its_own_tile() -> void:
	var pickup := _object(MapObjectDef.Category.PICKUP, Vector2i.ONE, Vector2i.ZERO)
	pickup.visit_limit = MapObjectDef.VisitLimit.CONSUMED
	assert_false(pickup.is_solid())
	assert_eq(pickup.entrance_cell(Vector2i(7, 8)), Vector2i(7, 8))
	assert_eq(pickup.validate(RESOURCES), PackedStringArray())
	pickup.entrance = Vector2i(0, 1)
	assert_eq(pickup.validate(RESOURCES), PackedStringArray([
		"object 'thing': a pickup is one tile, visited on that tile"]))


func test_pickup_must_be_consumed() -> void:
	var pickup := _object(MapObjectDef.Category.PICKUP, Vector2i.ONE, Vector2i.ZERO)
	assert_eq(pickup.validate(RESOURCES), PackedStringArray(["object 'thing': a pickup must be consumed"]))


func test_passive_object_needs_a_claim_cost() -> void:
	var mine := _object(MapObjectDef.Category.SITE, Vector2i(2, 1), Vector2i(1, 1))
	mine.passive = [_income(&"gold", 500)]
	assert_eq(mine.validate(RESOURCES), PackedStringArray([
		"object 'thing': passive effects need a claim cost"]))
	mine.claim_cost = {&"gold": 1000}
	assert_eq(mine.validate(RESOURCES), PackedStringArray())
	assert_true(mine.is_claimable())


func test_effect_with_unknown_resource_is_an_error() -> void:
	var mine := _object(MapObjectDef.Category.SITE, Vector2i(2, 1), Vector2i(1, 1))
	mine.passive = [_income(&"golld", 500)]
	mine.claim_cost = {&"gold": 1000, &"manpwr": 5}
	assert_eq(mine.validate(RESOURCES), PackedStringArray([
		"object 'thing': unknown resource 'manpwr'", "object 'thing': unknown resource 'golld'"]))


func test_describe_lists_effects_and_claim_cost() -> void:
	var mine := _object(MapObjectDef.Category.SITE, Vector2i(2, 1), Vector2i(1, 1))
	mine.passive = [_income(&"gold", 500)]
	mine.claim_cost = {&"gold": 1000, &"manpower": 20}
	assert_eq(mine.describe(), PackedStringArray(["500 gold per day", "Claim: 1000 gold, 20 manpower"]))


func test_describe_visit_limits() -> void:
	var ground := _object(MapObjectDef.Category.BUILDING, Vector2i(2, 1), Vector2i(1, 1))
	var experience := GrantExperienceEffect.new()
	experience.amount = 500
	ground.on_visit = [experience]
	ground.visit_limit = MapObjectDef.VisitLimit.ONCE_PER_HERO
	assert_eq(ground.describe(), PackedStringArray(["Visit: 500 experience", "Once per hero"]))
