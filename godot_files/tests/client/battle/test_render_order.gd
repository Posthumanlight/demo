extends GutTest
## RenderOrder (docs/design/combat-ui.md §1.4): the overlay first, see-through blocks after it, world labels last.


func test_priorities_go_overlay_then_see_through_then_labels() -> void:
	assert_lt(RenderOrder.OVERLAY, 0, "before every default-priority transparent thing (VFX pieces)")
	assert_lt(RenderOrder.OVERLAY, RenderOrder.MARK_UNDER, "marks on the ground lie over the highlights")
	assert_lt(RenderOrder.MARK_UNDER, RenderOrder.MARK, "a ring lies over the disc that marks the selected one")
	assert_lt(RenderOrder.MARK, RenderOrder.SEE_THROUGH, "see-through blocks always tint highlights and marks")
	assert_eq(RenderOrder.SEE_THROUGH, 0, "depth-sorted with VFX pieces (default priority)")
	assert_lt(RenderOrder.SEE_THROUGH, RenderOrder.LABEL_OUTLINE, "no block tints a label's outline")
	assert_lt(RenderOrder.LABEL_OUTLINE, RenderOrder.LABEL, "the text over its own outline")


func test_world_label_settings() -> void:
	var label := Label3D.new()
	RenderOrder.world_label(label)
	assert_eq(label.billboard, BaseMaterial3D.BILLBOARD_ENABLED)
	assert_true(label.no_depth_test)
	assert_eq(label.render_priority, RenderOrder.LABEL)
	assert_eq(label.outline_render_priority, RenderOrder.LABEL_OUTLINE)
	label.free()


func test_site_labels_are_world_labels() -> void:
	var state := BattleBuilder.new().map(["...."]).unit(1, Vector2i(0, 0)).unit(2, Vector2i(3, 0)) \
		.site(&"A", Vector2i(1, 0), "Alpha").build()
	var sites := SitesView.new()
	add_child_autofree(sites)
	sites.build(state, SidePalette.new())
	var labels := sites.find_children("*", "Label3D", true, false)
	assert_eq(labels.size(), 1)
	for label: Label3D in labels:
		assert_eq(label.text, "Alpha")
		assert_eq(label.render_priority, RenderOrder.LABEL)
		assert_eq(label.outline_render_priority, RenderOrder.LABEL_OUTLINE)
