class_name AbilityOperation
extends Resource
## One verb of an active ability, applied to each affected target in order (abilities.md §6). Abstract:
## DealDamageOperation, ResurrectOperation, GrantExtraTurnOperation (applying arrives with the ability
## service).


## Errors in the operation's data, checked when the holder compiles. `stats` is the holder's catalog registry.
func validate(_stats: StatRegistry, _tags: TagRegistry) -> PackedStringArray:
	return PackedStringArray()
