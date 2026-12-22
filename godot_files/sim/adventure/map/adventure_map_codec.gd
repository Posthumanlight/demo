class_name AdventureMapCodec
extends RefCounted
## Adventure maps as compact bytes (strategic-map-generation.md §7):
##   "MWAM" | file version u16 | body size u32 | SHA-256 (32 bytes) | body, Zstandard-compressed
## The body is the JSON of AdventureMapDef.to_dict(), so its fields are versioned there. The checksum covers the body size
## and the compressed body and is tested before anything is unpacked; numbers are little-endian.

const MAGIC := "MWAM"
const FILE_VERSION := 1
const HEADER_SIZE := 42
## Largest unpacked body, so that a crafted file can't fill the memory.
const MAX_BODY_SIZE := 4 * 1024 * 1024

const _SIZE_AT := 6
const _CHECKSUM_AT := 10


static func encode(map: AdventureMapDef) -> PackedByteArray:
	var body := _body(map)
	var payload := body.compress(FileAccess.COMPRESSION_ZSTD)
	var out := MAGIC.to_ascii_buffer()
	out.resize(_CHECKSUM_AT)
	out.encode_u16(MAGIC.length(), FILE_VERSION)
	out.encode_u32(_SIZE_AT, body.size())
	out.append_array(_checksum(out.slice(_SIZE_AT, _CHECKSUM_AT), payload))
	out.append_array(payload)
	return out


## SimResult with the AdventureMapDef, or what is wrong with the bytes.
static func decode(bytes: PackedByteArray) -> SimResult:
	if bytes.size() < HEADER_SIZE or bytes.slice(0, MAGIC.length()) != MAGIC.to_ascii_buffer():
		return _fail("not a map file")
	var version := bytes.decode_u16(MAGIC.length())
	if version != FILE_VERSION:
		return _fail("map file version %d is not supported (expected %d)" % [version, FILE_VERSION])
	var body_size := bytes.decode_u32(_SIZE_AT)
	if body_size > MAX_BODY_SIZE:
		return _fail("the map is too large (%d bytes, at most %d)" % [body_size, MAX_BODY_SIZE])
	var payload := bytes.slice(HEADER_SIZE)
	if payload.is_empty() or body_size == 0 \
			or bytes.slice(_CHECKSUM_AT, HEADER_SIZE) != _checksum(bytes.slice(_SIZE_AT, _CHECKSUM_AT), payload):
		return _fail("the map file is damaged")
	var body := payload.decompress(body_size, FileAccess.COMPRESSION_ZSTD)
	var json := JSON.new()
	if body.size() != body_size or json.parse(body.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return _fail("the map file is damaged")
	return AdventureMapDef.from_dict(json.data)


## SHA-256 (hex) of the map itself, whatever the compression: equal maps have equal hashes.
static func content_hash(map: AdventureMapDef) -> String:
	return _sha256(_body(map)).hex_encode()


static func _body(map: AdventureMapDef) -> PackedByteArray:
	return JSON.stringify(map.to_dict()).to_utf8_buffer()


static func _checksum(size_bytes: PackedByteArray, payload: PackedByteArray) -> PackedByteArray:
	return _sha256(size_bytes + payload)


static func _sha256(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()


static func _fail(message: String) -> SimResult:
	return SimResult.fail(PackedStringArray([message]))
