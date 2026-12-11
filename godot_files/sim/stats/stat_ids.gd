class_name StatIds
extends RefCounted
## The only place stat ids appear in code (docs/design/units-and-stats.md §2).
## Every id here must exist in the stat catalog (StatCatalog.validate enforces it); stats that
## only data refers to need no constant.

const HP := &"hp"
const ATTACK := &"attack"
const DEFENCE := &"defence"
const ATTACK_RANGE := &"attack_range"
const SPEED := &"speed"
const MOVEMENT := &"movement"
const SIZE := &"size"
const HEIGHT := &"height"
const ARMOR_PENETRATION := &"armor_penetration"
const CRIT_CHANCE := &"crit_chance"
const CRIT_MULTIPLIER := &"crit_multiplier"
const MAX_ENERGY := &"max_energy"
const ENERGY_REGEN := &"energy_regen"
const DAMAGE_TAKEN := &"damage_taken"
const ACTIONS_PER_TURN := &"actions_per_turn"

## Stats the code reads; a catalog missing any of them is invalid.
const REQUIRED: Array[StringName] = [
	HP, ATTACK, DEFENCE, ATTACK_RANGE, SPEED, MOVEMENT, SIZE, HEIGHT,
	ARMOR_PENETRATION, CRIT_CHANCE, CRIT_MULTIPLIER, MAX_ENERGY, ENERGY_REGEN, DAMAGE_TAKEN,
	ACTIONS_PER_TURN,
]
