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
