class_name TurnClash
extends RefCounted
## Why the turns of two players exclude each other (docs/strategic design/map-turns-and-orders.md §2.3).

## USED: both used the same object or guard. TERRITORY: their armies met. ORDER: anything else that would come out differently
## depending on whose turn came first.
enum Kind { USED, TERRITORY, ORDER }

## Always the lower player first.
var a := 0
var b := 0
var kind: Kind = Kind.USED
## Object or guard id, or territory index; 0 for ORDER.
var id := 0


static func create(p_a: int, p_b: int, p_kind: Kind, p_id: int) -> TurnClash:
	var out := new()
	out.a = mini(p_a, p_b)
	out.b = maxi(p_a, p_b)
	out.kind = p_kind
	out.id = p_id
	return out


func involves(player: int) -> bool:
	return player == a or player == b


## Whom `player` clashed with.
func other(player: int) -> int:
	return b if player == a else a
