class_name ResourceText
extends RefCounted
## Resources in the player's words.


## "500 gold, 2 metals", in the rules' order of resources; "nothing" without any.
static func list(amounts: Dictionary[StringName, int], rules: AdventureRules) -> String:
	var parts := PackedStringArray()
	for id in rules.resource_ids():
		if amounts.get(id, 0) != 0:
			parts.append("%d %s" % [amounts[id], rules.resource(id).display_name.to_lower()])
	return ", ".join(parts) if not parts.is_empty() else "nothing"
