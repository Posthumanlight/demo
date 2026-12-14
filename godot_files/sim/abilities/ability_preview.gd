class_name AbilityPreview
extends RefCounted
## What using an ability would do (AbilityService.preview), for the client and the AI. Exact except for crits,
## like DamagePreview. Never changes the battle.

## Whether the ability can be used on this target (AbilityService.validate: ability, costs, target; the turn
## guard is the engine's). On failure the rest is empty.
var result: OrderResult
## The cells the ability covers, for highlighting.
var area_cells: Array[Vector2i] = []
## The affected units, in resolution order.
var affected_ids: Array[int] = []
## Unit id -> the damage it would take (from the ability's first damage operation).
var damage: Dictionary[int, DamagePreview] = {}
