class_name TagQuery
extends Resource
## Selects tag carriers (docs/design/tags.md §4). A carrier is any object with has_tag(tag) -> bool
## (units, attack profiles, TagSet; later effects and terrain); it answers from its effective set.
## All non-empty fields must match; an empty query matches everything.

## Every listed tag.
@export var all: Array[StringName] = []
## At least one listed tag (ignored if empty).
@export var any: Array[StringName] = []
## None of the listed tags.
@export var none: Array[StringName] = []


static func create(p_all: Array[StringName] = [], p_any: Array[StringName] = [],
		p_none: Array[StringName] = []) -> TagQuery:
	var q := TagQuery.new()
	q.all = p_all.duplicate()
	q.any = p_any.duplicate()
	q.none = p_none.duplicate()
	return q


func matches(carrier: Object) -> bool:
	if carrier == null:
		return false
	for tag in all:
		if not carrier.has_tag(tag):
			return false
	if not any.is_empty():
		var found := false
		for tag in any:
			if carrier.has_tag(tag):
				found = true
				break
		if not found:
			return false
	for tag in none:
		if carrier.has_tag(tag):
			return false
	return true


func validate(registry: TagRegistry) -> PackedStringArray:
	var errors := PackedStringArray()
	for tag in registry.unknown(all + any + none):
		errors.append("tag query uses unknown tag '%s'" % tag)
	return errors
