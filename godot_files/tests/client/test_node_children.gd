extends GutTest
## Emptying a view before it is built again.


func test_children_are_gone_at_once_and_freed_later() -> void:
	var parent: Node = add_child_autofree(Node.new())
	var first := Node.new()
	first.name = "Part"
	parent.add_child(first)
	parent.add_child(Node.new())
	NodeChildren.clear(parent)
	assert_eq(parent.get_child_count(), 0)
	assert_true(first.is_queued_for_deletion())
	var next := Node.new()
	next.name = "Part"
	parent.add_child(next)
	assert_eq(next.name, &"Part", "the name is free again")
	await wait_physics_frames(2)
	assert_false(is_instance_valid(first))
