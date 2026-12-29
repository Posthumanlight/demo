class_name ResourceText
extends RefCounted
## Resources in the player's words.


## "500 gold, 2 metals, 500 experience", in the order players see them everywhere; "nothing" without any.
static func list(amounts: Dictionary[StringName, int], rules: AdventureRules, experience := 0) -> String:
	var parts := PackedStringArray()
	for def in rules.resources_in_order():
		if amounts.get(def.id, 0) != 0:
			parts.append("%d %s" % [amounts[def.id], def.display_name.to_lower()])
	if experience != 0:
		parts.append("%d experience" % experience)
	return ", ".join(parts) if not parts.is_empty() else "nothing"
