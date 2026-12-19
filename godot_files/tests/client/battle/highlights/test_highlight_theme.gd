extends GutTest

const THEME_PATH := "res://client/battle/highlights/highlight_theme.tres"
const VIEW_LAYERS: Array[StringName] = [&"deploy", &"ability_range", &"reach", &"pass_only", &"zoc",
		&"ability_area", &"path", &"attack_target", &"active", &"selection", &"target", &"destination", &"ping"]


func _layer(id: StringName, edge_width := 0.05) -> HighlightLayerStyle:
	var style := HighlightLayerStyle.new()
	style.id = id
	style.edge_width = edge_width
	return style


func test_default_theme_is_valid() -> void:
	var theme := load(THEME_PATH) as HighlightTheme
	assert_not_null(theme)
	assert_eq(theme.validate(), PackedStringArray())


func test_default_theme_has_every_view_layer() -> void:
	var theme := load(THEME_PATH) as HighlightTheme
	for id in VIEW_LAYERS:
		assert_gt(theme.index_of(id), -1, String(id))
	assert_eq(theme.index_of(&"nope"), -1)


func test_default_theme_draw_order_and_kinds() -> void:
	var theme := load(THEME_PATH) as HighlightTheme
	assert_eq(theme.layers.size(), VIEW_LAYERS.size())
	for i in VIEW_LAYERS.size():
		assert_eq(theme.index_of(VIEW_LAYERS[i]), i)
	var active := theme.layers[theme.index_of(&"active")]
	assert_eq(active.kind, HighlightLayerStyle.Kind.FOOTPRINT)
	assert_eq(theme.layers[theme.index_of(&"reach")].kind, HighlightLayerStyle.Kind.AREA)
	assert_eq(theme.layers[theme.index_of(&"path")].pattern, HighlightLayerStyle.Pattern.DOTS)
	assert_true(theme.layers[theme.index_of(&"ping")].pulse)
	var destination := theme.layers[theme.index_of(&"destination")]
	assert_eq(destination.kind, HighlightLayerStyle.Kind.AREA, "a destination may overlap the mover's own footprint")
	assert_true(destination.pulse)


func test_validate_rejects_duplicates_too_many_and_bad_widths() -> void:
	var dup := HighlightTheme.new()
	dup.layers = [_layer(&"reach"), _layer(&"reach")]
	var errors := dup.validate()
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "reach")

	var many := HighlightTheme.new()
	var layers: Array[HighlightLayerStyle] = []
	for i in HighlightTheme.MAX_LAYERS + 1:
		layers.append(_layer(StringName("l%d" % i)))
	many.layers = layers
	errors = many.validate()
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "16")

	var wide := HighlightTheme.new()
	wide.layers = [_layer(&"wide", 0.3)]
	errors = wide.validate()
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "wide")
