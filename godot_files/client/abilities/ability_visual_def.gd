class_name AbilityVisualDef
extends Resource
## How an active ability looks when used (docs/design/vfx.md; client only, rules data never refers to it).
## One file per ability, client/abilities/visuals/<ability id>.tres. Abilities without one use the default
## (BattleVfxDefaults.ability).

@export var ability_id: StringName
## Played from the caster's chest to the aim point (a commander caster, off the board, gets the impact only).
## Null = none.
@export var vfx: VfxDef
## True: the effect runs level from the caster to the far edge of the last covered cell, along the direction aimed
## (a beam down the whole line). False: it ends at the aim point.
@export var to_area_end: bool = false
## True: every target is hit in the same moment. False: one after another, in the order the rules resolved them.
@export var hits_together: bool = false
## Played once on every covered cell. Null = none.
@export var cell_piece: PackedScene
## Seconds event playback waits after the cell pieces start.
@export var cell_hold_seconds: float = 0.21
