class_name BattleEvent
extends SimEvent
## Something that happened in the battle. Produced by order handlers, the turn flow and triggers; the client
## animates only from events, and they are what gets sent over the network / stored for replays.
## Envelope (docs/design/conditions-and-events.md §3): `cause` and `depth` trace which trigger produced the
## event; they are set only by TriggerDispatcher.

## Bump when the serialized shape of any event changes.
const VERSION := 1
## Unit id meaning "no unit" in role accessors (unit ids start at 1).
const NO_UNIT := 0

## Id of the trigger whose action produced this event; empty for direct results of an order or the turn flow.
var cause: StringName = &""
## 0 for direct results; +1 per trigger level (chain limit: TriggerDispatcher.CHAIN_LIMIT).
var depth := 0


func version() -> int:
	return VERSION


## The acting unit of the event (trigger `source` role), or NO_UNIT. Overridden where meaningful.
func source_unit_id() -> int:
	return NO_UNIT


## The unit acted on (trigger `target` role), or NO_UNIT. Overridden where meaningful.
func target_unit_id() -> int:
	return NO_UNIT


## Tags of the ability involved (trigger `ability` role); empty if none.
func ability_tags() -> Array[StringName]:
	return []


func to_dict() -> Dictionary:
	var d := super()
	d["cause"] = String(cause)
	d["depth"] = depth
	return d


## Restores the envelope fields after a type's decoder (registered as BattleEventCodec's finisher).
static func read_envelope(event: BattleEvent, d: Dictionary) -> void:
	event.cause = StringName(str(d.get("cause", "")))
	event.depth = int(d.get("depth", 0))
