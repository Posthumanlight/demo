class_name AdventureMapFile
extends RefCounted
## Map files on disk. The bytes are AdventureMapCodec's.

const EXTENSION := "mwmap"
## Compressed files are smaller than the unpacked limit; anything larger isn't read at all.
const _MAX_FILE_SIZE := AdventureMapCodec.HEADER_SIZE + AdventureMapCodec.MAX_BODY_SIZE


## Creates missing folders. SimResult with the file size in bytes.
static func write(path: String, map: AdventureMapDef) -> SimResult:
	var folder_error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if folder_error != OK:
		return _fail("write", path, folder_error)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return _fail("write", path, FileAccess.get_open_error())
	var bytes := AdventureMapCodec.encode(map)
	file.store_buffer(bytes)
	if file.get_error() != OK:
		return _fail("write", path, file.get_error())
	return SimResult.ok(bytes.size())


## SimResult with the AdventureMapDef.
static func read(path: String) -> SimResult:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _fail("open", path, FileAccess.get_open_error())
	if file.get_length() > _MAX_FILE_SIZE:
		return SimResult.fail(PackedStringArray(["%s is too large to be a map file" % path]))
	return AdventureMapCodec.decode(file.get_buffer(file.get_length()))


static func _fail(action: String, path: String, error: Error) -> SimResult:
	return SimResult.fail(PackedStringArray(["can't %s %s: %s" % [action, path, error_string(error)]]))
