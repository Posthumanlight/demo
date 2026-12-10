class_name DamagePreview
extends RefCounted
## What a damage request will do, with and without a critical hit
## (docs/design/attacks-and-damage.md §4.4). Only the crit is random, so this is exact.

var normal: DamageBreakdown
var critical: DamageBreakdown
## Creatures the target loses without / with a crit.
var kills_normal := 0
var kills_critical := 0
## Chance of a crit in percent, clamped to 0..100.
var crit_chance := 0
## The target's creature count before the damage.
var target_count := 0
