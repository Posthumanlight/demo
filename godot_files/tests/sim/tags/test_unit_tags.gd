extends GutTest
## A unit's effective tags with runtime grants (docs/design/tags.md §3.1).

var tags: ActorTags


func before_each() -> void:
	var base: Array[StringName] = [&"cavalry"]
	tags = ActorTags.new(TagFixtures.registry(), base)


func _list(items: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(items)
	return out


func test_base_tags() -> void:
	assert_true(tags.has(&"cavalry"))
	assert_false(tags.has(&"infantry"))


func test_granted_tags_expand() -> void:
	tags.grant(&"ability:drop_pod", _list([&"space_marine"]))
	assert_true(tags.has(&"space_marine"))
	assert_true(tags.has(&"infantry"), "granted tags expand through grants")
	assert_eq(tags.effective(), _list([&"cavalry", &"human", &"infantry", &"space_marine"]))


func test_revoking_a_source_removes_only_its_tags() -> void:
	tags.grant(&"a", _list([&"veteran"]))
	tags.grant(&"b", _list([&"undead"]))
	tags.revoke(&"a")
	assert_false(tags.has(&"veteran"))
	assert_true(tags.has(&"undead"))
	assert_true(tags.has(&"cavalry"), "base tags stay")


func test_two_sources_granting_the_same_tag() -> void:
	tags.grant(&"a", _list([&"veteran"]))
	tags.grant(&"b", _list([&"veteran"]))
	tags.revoke(&"a")
	assert_true(tags.has(&"veteran"), "still granted by b")


func test_regranting_replaces() -> void:
	tags.grant(&"a", _list([&"veteran"]))
	tags.grant(&"a", _list([&"undead"]))
	assert_false(tags.has(&"veteran"))
	assert_true(tags.has(&"undead"))
