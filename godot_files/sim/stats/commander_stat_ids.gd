class_name CommanderStatIds
extends RefCounted
## The only place commander stat ids appear in code. They live in their own catalog
## (data/stats/commander_stat_catalog.tres), separate from the unit stats in StatIds.

const ATTACK := &"attack"
const DEFENCE := &"defence"
const MAGIC := &"magic"
const MAX_TACTICS_POINTS := &"max_tactics_points"
const SPEED := &"speed"
const ACTIONS_PER_TURN := &"actions_per_turn"

## The side-wide Tactics Points pool, capped by MAX_TACTICS_POINTS.
const TACTICS_POINTS := &"tactics_points"

const REQUIRED: Array[StringName] = [ATTACK, DEFENCE, MAGIC, MAX_TACTICS_POINTS, SPEED, ACTIONS_PER_TURN]
const REQUIRED_POOLS: Array[StringName] = [TACTICS_POINTS]
