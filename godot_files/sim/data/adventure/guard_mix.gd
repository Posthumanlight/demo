class_name GuardMix
extends Resource
## One way to make up a guard's army (GuardArmyDef): from how many different unit types, and how often.

@export_range(1, ArmyStack.MAX_STACKS) var types := 1
## How often, against the weights of the other rows a guard is strong enough for.
@export var weight := 1
## Weaker guards never get this many types.
@export var min_strength := 0
