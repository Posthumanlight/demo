class_name AbilityVisualDef
extends Resource
## How an active ability looks when used (docs/design/vfx.md; client only, rules data never refers to it).
## One file per ability, client/abilities/visuals/<ability id>.tres. Abilities without one use the default
## (BattleVfxDefaults.ability).

@export var ability_id: StringName
## Played from the caster's chest to the aim point (a commander caster, off the board, gets the impact only).
## Null = none.
@export var vfx: VfxDef
## Played once on every covered cell. Null = none.
@export var cell_piece: PackedScene
## Seconds event playback waits after the cell pieces start.
@export var cell_hold_seconds: float = 0.21
