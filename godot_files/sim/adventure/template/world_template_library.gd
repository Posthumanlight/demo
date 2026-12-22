class_name WorldTemplateLibrary
extends RefCounted
## The world templates of a folder, parsed and checked.

const DEFAULT_DIR := "res://data/adventure/templates"


## SimResult with Dictionary[StringName, WorldTemplate] (id -> template, sorted by id), or the mistakes of every file, each
## starting with the file's name.
static func load_all(dir: String, rules: AdventureRules) -> SimResult:
	var templates: Dictionary[StringName, WorldTemplate] = {}
	var errors := PackedStringArray()
	for path in ContentIndex.files(dir, ".json"):
		var result := WorldTemplateParser.parse(FileAccess.get_file_as_string(path))
		var problems := result.errors.duplicate()
		if result.is_ok():
			var template: WorldTemplate = result.value
			if String(template.id) != path.get_file().get_basename():
				problems.append("the id '%s' must match the file name" % template.id)
			problems.append_array(template.validate(rules))
			templates[template.id] = template
		for problem in problems:
			errors.append("%s: %s" % [path.get_file(), problem])
	return SimResult.ok(templates) if errors.is_empty() else SimResult.fail(errors)
