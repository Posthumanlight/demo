class_name ClipResolver
extends RefCounted
## Picks the clip a figure plays for an action: the first spec along UnitAction.chain(action) whose clip the
## model actually has. A missing clip is treated as unmapped (no error), so a re-exported model degrades to
## fallbacks instead of breaking playback.


static func resolve(def: UnitVisualDef, action: StringName, available: PackedStringArray) -> ClipSpec:
	if def == null:
		return null
	for candidate in UnitAction.chain(action):
		var spec: ClipSpec = def.clips.get(candidate)
		if spec != null and available.has(String(spec.clip)):
			return spec
	return null
