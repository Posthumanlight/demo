class_name CombatTags
extends RefCounted
## Tags that combat code itself assigns (docs/design/tags.md). Data-only tags need no constant, but every
## tag listed here must exist in the tag catalog (TagCatalog.validate checks REQUIRED).

const ATTACK := &"attack"
const MELEE := &"melee"
const RANGED := &"ranged"

const REQUIRED: Array[StringName] = [ATTACK, MELEE, RANGED]
