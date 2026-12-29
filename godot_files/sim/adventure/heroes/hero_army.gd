class_name HeroArmy
extends RefCounted
## The units a hero leads (docs/strategic design/armies.md §1): up to ArmyStack.MAX_STACKS stacks, one per unit type.

var stacks: Array[ArmyStack] = []


## Whether so many more units of a type fit in.
func has_room(unit_id: StringName, count: int) -> bool:
	var stack := _stack_of(unit_id)
	if stack == null:
		return stacks.size() < ArmyStack.MAX_STACKS and count <= ArmyStack.MAX_COUNT
	return stack.count + count <= ArmyStack.MAX_COUNT


## Expects that there is room.
func add(unit_id: StringName, count: int) -> void:
	var stack := _stack_of(unit_id)
	if stack == null:
		stacks.append(ArmyStack.create(unit_id, count))
	else:
		stack.count += count


func to_list() -> Array:
	return stacks.map(func(stack: ArmyStack) -> Dictionary: return stack.to_dict())


static func read(reader: JsonReader, key: String, rules: AdventureRules) -> HeroArmy:
	var out := new()
	for part in reader.objects(key):
		var stack := ArmyStack.read(part)
		if stack.unit_id != &"" and rules.unit(stack.unit_id) == null:
			part.fail("unit", "unknown unit '%s'" % stack.unit_id)
		elif out._stack_of(stack.unit_id) != null:
			part.fail("unit", "'%s' is listed twice" % stack.unit_id)
		out.stacks.append(stack)
	if out.stacks.size() > ArmyStack.MAX_STACKS:
		reader.fail(key, "more than %d stacks" % ArmyStack.MAX_STACKS)
	return out


## Null if the army has none of them.
func _stack_of(unit_id: StringName) -> ArmyStack:
	for stack in stacks:
		if stack.unit_id == unit_id:
			return stack
	return null
