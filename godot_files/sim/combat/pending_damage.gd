class_name PendingDamage
extends RefCounted
## Damage in flight between the pipeline and the target's stack: the `event` role of before-phase damage
## hooks (docs/design/conditions-and-events.md §4.5). Hooks may change the amount (any value ≥ 0: the
## minimum-1 rule has already run) or cancel it; every change is recorded in the trace with the hook's id.

var request: DamageRequest
var amount: int
var cancelled := false
var trace: ValueTrace


func _init(p_request: DamageRequest, p_amount: int, p_trace: ValueTrace) -> void:
	request = p_request
	amount = p_amount
	trace = p_trace


## Sets the amount (never below 0), recorded as a `hook` step from `source`.
func set_amount(new_amount: int, source: StringName) -> void:
	var next := maxi(0, new_amount)
	trace.add(&"hook", &"", source, next - amount, amount, next)
	amount = next


## The hit is negated: no damage, flagged as cancelled, recorded as a `cancel` step from `source`.
func cancel(source: StringName) -> void:
	trace.add(&"cancel", &"", source, 0, amount, 0)
	amount = 0
	cancelled = true
