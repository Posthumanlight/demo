class_name BattleVfxDefaults
extends Resource
## The battle's fallback VFX (docs/design/vfx.md): what a unit action or an ability plays when its own visual
## has nothing. Data, so the default look is tuned like any effect.

## Loaded by BattleVfx.create_default. (No `static func load_default() -> BattleVfxDefaults` here: a static
## returning this Resource's own class leaks scripts at exit in Godot 4.7.2 when another script references it.)
const PATH := "res://client/units/vfx/battle_vfx_defaults.tres"

## UnitAction id -> effect, read along the clip fallback chain (UnitAction.lookup).
@export var attack: Dictionary[StringName, VfxDef] = {}
@export var ability: AbilityVisualDef

