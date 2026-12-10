class_name DamageBreakdown
extends RefCounted
## The value after each step of the damage pipeline (docs/design/attacks-and-damage.md §4.2),
## for tests, previews and combat-log UI.

## Steps 1–2: (per-creature value + flat mods) × count, then percent and multiply mods, then the
## request's percent.
var base := 0
var critical := false
## Step 3 (equals `base` without a crit).
var after_crit := 0
## Step 4: max(0, defense − armor penetration); 0 if the damage ignores defense.
var effective_defense := 0
var after_defense := 0
## Step 5: the target's damage_taken percentage.
var damage_taken := 100
var after_taken := 0
## Step 6: the HP actually removed (after the minimum-1 rule).
var amount := 0
