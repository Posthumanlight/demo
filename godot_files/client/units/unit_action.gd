class_name UnitAction
extends RefCounted
## The semantic actions a unit figure can play. Visual defs map actions to clips (UnitVisualDef.clips);
## an action without a clip falls back along FALLBACK, so a model needs only the clips it actually has.

const IDLE := &"idle"
const MOVE := &"move"
const ATTACK := &"attack"
const ATTACK_MELEE := &"attack_melee"
const ATTACK_RANGED := &"attack_ranged"
const CAST := &"cast"
const HIT := &"hit"
const DEATH := &"death"
const REVIVE := &"revive"

## The one fallback table: action -> the action tried next when it has no playable clip.
const FALLBACK := {
	ATTACK_MELEE: ATTACK,
	ATTACK_RANGED: ATTACK,
	CAST: ATTACK,
}


## `action`, then each fallback in order.
static func chain(action: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	var current := action
	while current != &"" and not result.has(current):
		result.append(current)
		current = FALLBACK.get(current, &"")
	return result


## The value `table` holds for `action` or its first fallback that has one; null if none does.
static func lookup(table: Dictionary, action: StringName) -> Variant:
	for candidate in chain(action):
		if table.has(candidate):
			return table[candidate]
	return null
