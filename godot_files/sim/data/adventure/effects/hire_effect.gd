class_name HireEffect
extends OpenScreenEffect
## A mercenary camp: hires out a few unit types, other ones every week (docs/strategic design/armies.md §2). Opens its window;
## hiring is an order of its own (HireOrder).

## How many different unit types are on offer.
@export var types := 2
## The strength that all creatures of one type make up together.
@export var worth := 150


func describe() -> String:
	return "Hires out %d unit types, new ones every week" % types


func validate(resource_ids: Array[StringName]) -> PackedStringArray:
	var errors := super(resource_ids)
	if types < 1 or types > ArmyStack.MAX_STACKS:
		errors.append("a camp hires out 1 to %d unit types" % ArmyStack.MAX_STACKS)
	if worth < 1:
		errors.append("the worth of a stack must be >= 1")
	return errors
