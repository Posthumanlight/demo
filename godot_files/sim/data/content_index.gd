class_name ContentIndex
extends RefCounted
## The one recursive scan of content folders. Content is nested `<root>/<faction>/<family>/<id>.<ext>`
## (units, unit visuals, unit models), and every reader finds files here instead of hard-coding paths.
## Uses ResourceLoader.list_directory, which lists resources under their source names in exported builds too
## (no `.remap` / `.import` / `.uid` entries). Results are sorted, so iteration order is deterministic.

const UNITS_ROOT := "res://data/units/"


## Every resource under `root` (recursive) whose name ends with `extension` ("" = any), as sorted full paths.
## A missing root yields an empty list.
static func files(root: String, extension := ".tres") -> PackedStringArray:
	var found := PackedStringArray()
	_collect(root.trim_suffix("/") + "/", extension, found)
	found.sort()
	return found


## File stem -> full path for every file under `root`. Fails when two files share a stem (ids must be unique).
static func paths_by_stem(root: String, extension := ".tres") -> SimResult:
	var paths: Dictionary[StringName, String] = {}
	var errors := PackedStringArray()
	for path in files(root, extension):
		var stem := StringName(path.get_file().get_basename())
		if paths.has(stem):
			errors.append("duplicate id '%s': %s and %s" % [stem, paths[stem], path])
		else:
			paths[stem] = path
	if not errors.is_empty():
		return SimResult.fail(errors)
	return SimResult.ok(paths)


static func _collect(dir: String, extension: String, into: PackedStringArray) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			_collect(dir + entry, extension, into)
		elif extension.is_empty() or entry.ends_with(extension):
			into.append(dir + entry)
