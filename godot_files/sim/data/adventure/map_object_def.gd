class_name MapObjectDef
extends Resource
## A type of object on adventure-map tiles: node, resource site, building or pickup (items-and-map-sites.md §2). One
## class made of blocks: a new object is a data file, a new kind of effect is one MapObjectEffect class. Where objects
## stand is AdventureObject; who owns them is match state. Icons and models are client data keyed by `id`.

enum Category { CITY, CONTROL_NODE, SITE, BUILDING, PICKUP }
## How often its visit effects work. CONSUMED: once, then the object disappears.
enum VisitLimit { ALWAYS, ONCE_PER_HERO, CONSUMED }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var category: Category = Category.BUILDING
## Footprint in tiles; an object's anchor is its top-left tile.
@export var size := Vector2i.ONE
## The visit tile, as an offset from the anchor.
@export var entrance := Vector2i(0, 1)
## What it is worth to a player: balances maps and sets the strength of its guard.
@export var value := 0
## Resource id -> amount for claiming it without an army. Only for objects with passive effects.
@export var claim_cost: Dictionary[StringName, int] = {}
@export var passive: Array[PassiveEffect] = []
@export var on_visit: Array[VisitEffect] = []
@export var visit_limit: VisitLimit = VisitLimit.ALWAYS


func is_node() -> bool:
	return category == Category.CITY or category == Category.CONTROL_NODE


## Solid objects block their footprint; a pickup lies on a walkable tile.
func is_solid() -> bool:
	return category != Category.PICKUP


## Whether a player can own it (apart from nodes, whose ownership has its own rules).
func is_claimable() -> bool:
	return not passive.is_empty()


## The footprint's tiles, row-major.
func footprint(anchor: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			out.append(anchor + Vector2i(x, y))
	return out


func entrance_cell(anchor: Vector2i) -> Vector2i:
	return anchor + entrance


## Its first visit effect of a class, e.g. TradeEffect; null when it offers no such thing. The rules of orders given here and the
## windows both look it up like this.
func offer(type: Script) -> VisitEffect:
	for effect in on_visit:
		if is_instance_of(effect, type):
			return effect
	return null


## What it does, one line per fact.
func describe() -> PackedStringArray:
	var lines := PackedStringArray()
	for effect in passive:
		lines.append(effect.describe())
	for effect in on_visit:
		lines.append(effect.describe())
	if visit_limit == VisitLimit.ONCE_PER_HERO:
		lines.append("Once per hero")
	elif visit_limit == VisitLimit.CONSUMED:
		lines.append("Disappears when taken")
	if not claim_cost.is_empty():
		var parts := PackedStringArray()
		for resource in claim_cost:
			parts.append("%d %s" % [claim_cost[resource], resource])
		lines.append("Claim: " + ", ".join(parts))
	return lines


func validate(resource_ids: Array[StringName]) -> PackedStringArray:
	var problems := PackedStringArray()
	if size.x < 1 or size.y < 1:
		problems.append("the footprint must be at least 1x1")
	elif is_solid():
		var box := Rect2i(Vector2i.ZERO, size)
		if box.has_point(entrance) or not box.grow(1).has_point(entrance):
			problems.append("the entrance must be next to the footprint")
	elif size != Vector2i.ONE or entrance != Vector2i.ZERO:
		problems.append("a pickup is one tile, visited on that tile")
	if not is_solid() and visit_limit != VisitLimit.CONSUMED:
		problems.append("a pickup must be consumed")
	if not is_node() and value < 1:
		problems.append("the value must be >= 1")
	if visit_limit != VisitLimit.CONSUMED and on_visit.any(func(effect: VisitEffect) -> bool:
			return effect != null and not effect.uses_up()):
		problems.append("a choice must be consumed")
	if claim_cost.is_empty() and not passive.is_empty():
		problems.append("passive effects need a claim cost")
	if not claim_cost.is_empty() and passive.is_empty():
		problems.append("a claim cost needs passive effects")
	for resource in claim_cost:
		problems.append_array(MapObjectEffect.check_amount(resource, claim_cost[resource], resource_ids))
	for slot: Array in [passive, on_visit]:
		for effect: MapObjectEffect in slot:
			if effect == null:
				problems.append("empty effect")
			else:
				problems.append_array(effect.validate(resource_ids))
	var errors := PackedStringArray()
	if id == &"":
		errors.append("an object has an empty id")
	for problem in problems:
		errors.append("object '%s': %s" % [id, problem])
	return errors
