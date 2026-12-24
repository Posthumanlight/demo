class_name TurnsClashedEvent
extends AdventureEvent
## Two players got in each other's way: their day starts again. Only the two of them learn of it.

const TYPE := &"turns_clashed"

var clash: TurnClash


func _init(p_clash: TurnClash) -> void:
	clash = p_clash


static func from_dict(d: Dictionary) -> TurnsClashedEvent:
	return new(TurnClash.create(int(d["a"]), int(d["b"]), int(d["kind"]) as TurnClash.Kind, int(d["id"])))


func event_type() -> StringName:
	return TYPE


func _payload() -> Dictionary:
	return {"a": clash.a, "b": clash.b, "kind": clash.kind, "id": clash.id}
