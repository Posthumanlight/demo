class_name HeroStatIds
extends RefCounted
## The only place the ids of heroes' map stats appear in code (docs/strategic design/heroes.md §4). They live in their own catalog
## (data/stats/hero_stat_catalog.tres), separate from what the hero is in battle (CommanderStatIds).

const MOVEMENT := &"movement"
const EXPERIENCE_PCT := &"experience_pct"
const TRADE_PCT := &"trade_pct"
const HIRE_DISCOUNT_PCT := &"hire_discount_pct"

const REQUIRED: Array[StringName] = [MOVEMENT, EXPERIENCE_PCT, TRADE_PCT, HIRE_DISCOUNT_PCT]
