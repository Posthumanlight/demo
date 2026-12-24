class_name AdventureOrderResult
extends RefCounted
## Outcome of an order on the adventure map: a stable code (the same list as in battle, so clients word them in one place)
## plus the events it produced.

var code: OrderResult.Code = OrderResult.Code.OK
var message := ""
var events: Array[AdventureEvent] = []


static func ok(p_events: Array[AdventureEvent] = []) -> AdventureOrderResult:
	var r := new()
	r.events = p_events
	return r


static func fail(p_code: OrderResult.Code, p_message: String) -> AdventureOrderResult:
	var r := new()
	r.code = p_code
	r.message = p_message
	return r


func is_ok() -> bool:
	return code == OrderResult.Code.OK
