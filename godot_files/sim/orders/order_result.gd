class_name OrderResult
extends RefCounted
## Outcome of validating or processing an order: a stable error code (sent to
## clients, so never renumber existing entries) plus the events it produced.

enum Code {
	OK = 0,
	UNKNOWN_UNIT = 1,
	EMPTY_PATH = 2,
	NOT_ADJACENT = 3,
	BLOCKED = 4,
	OVER_BUDGET = 5,
	MOVEMENT_ENDED = 6,
	CANNOT_STOP = 7,
	UNSUPPORTED_ORDER = 8,
	UNKNOWN_MOVEMENT_MODE = 9,
	UNKNOWN_TARGET = 10,
	INVALID_TARGET = 11,
	NOT_HOSTILE = 12,
	OUT_OF_RANGE = 13,
	NO_LINE_OF_SIGHT = 14,
	BATTLE_NOT_STARTED = 15,
	BATTLE_OVER = 16,
	NOT_ACTIVE_UNIT = 17,
	MOVE_USED = 18,
	ACTION_USED = 19,
	## A destroyed stack can't be placed back on the board (no free cells near its corpse).
	NO_FREE_SPACE = 20,
	## An ability's pool cost (energy, Tactics Points) can't be paid.
	NOT_ENOUGH_RESOURCE = 21,
	## The ability's cooldown is still running.
	ON_COOLDOWN = 22,
	## The actor has no active ability with that id.
	UNKNOWN_ABILITY = 23,
	## A deployment order outside the deployment phase (docs/design/deployment.md).
	NOT_DEPLOYING = 24,
	## The order's side is not the side deploying now.
	NOT_DEPLOYING_SIDE = 25,
	## The unit's footprint would leave its side's deploy zone.
	OUTSIDE_DEPLOY_ZONE = 26,
	## Orders on the adventure map (docs/strategic design/map-turns-and-orders.md).
	UNKNOWN_HERO = 27,
	NOT_YOUR_HERO = 28,
	## The player has ended the turn, or somebody else is playing.
	NOT_YOUR_TURN = 29,
	## Another own hero stands on the last tile of the path.
	TILE_TAKEN = 30,
	## The hero doesn't stand at that place, or the place is gone or has nothing of the kind.
	NOT_THERE = 31,
	## The place or the hero's level-up doesn't offer this, or not that much of it.
	NOT_ON_OFFER = 32,
	## The hero's army has no place for the units.
	ARMY_FULL = 33,
}

var code: Code = Code.OK
var message := ""
var events: Array[BattleEvent] = []


static func ok(p_events: Array[BattleEvent] = []) -> OrderResult:
	var r := OrderResult.new()
	r.events = p_events
	return r


static func fail(p_code: Code, p_message: String) -> OrderResult:
	var r := OrderResult.new()
	r.code = p_code
	r.message = p_message
	return r


func is_ok() -> bool:
	return code == Code.OK
