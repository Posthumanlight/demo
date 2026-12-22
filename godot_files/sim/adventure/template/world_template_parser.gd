class_name WorldTemplateParser
extends RefCounted
## Reads a world template from JSON text. Checks the shape (fields, types, limits, names of regions); the rules that need
## the game's content are WorldTemplate.validate.

const FORMAT := 1


## SimResult with the WorldTemplate, or every mistake with its place in the file.
static func parse(text: String) -> SimResult:
	var parsed := JsonReader.parse(text)
	if not parsed.is_ok():
		return parsed
	var reader: JsonReader = parsed.value
	var format := reader.int_field("format", 0, 1 << 30)
	if reader.errors().is_empty() and format != FORMAT:
		return SimResult.fail(PackedStringArray(["format %d is not supported (expected %d)" % [format, FORMAT]]))
	var template := WorldTemplate.new()
	template.id = reader.string_field("id")
	if template.id != &"" and RegEx.create_from_string("^[a-z0-9_]+$").search(template.id) == null:
		reader.fail("id", "use only a-z, 0-9 and _")  # it becomes part of file names
	template.name = reader.string_field("name")
	template.description = reader.string_field("description", "")
	var region_index: Dictionary[StringName, int] = {}
	for part in reader.objects("regions"):
		var region := RegionSpec.read(part)
		if region_index.has(region.id):
			part.fail("id", "'%s' is already used" % region.id)
		else:
			region_index[region.id] = template.regions.size()
		template.regions.append(region)
	for part in reader.objects("connections"):
		template.connections.append(ConnectionSpec.read(part, region_index))
	reader.finish()
	return SimResult.ok(template) if reader.errors().is_empty() else SimResult.fail(reader.errors())
