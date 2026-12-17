class_name SightTags
extends RefCounted
## Tag ids the line-of-sight rules check (docs/design/attacks-and-damage.md §3, tags.md). Rules check only these
## effect tags; keywords such as [Towering] and [Artillery] grant them in the tag catalog.

## The unit's own shots and abilities need no line of sight.
const IGNORES_LINE_OF_SIGHT := &"ignores_line_of_sight"
## Shots and abilities aimed at the unit need no line of sight.
const ALWAYS_VISIBLE := &"always_visible"
## The unit blocks every viewer's lines, friend or foe (wins over NEVER_BLOCKS_SIGHT).
const BLOCKS_SIGHT := &"blocks_sight"
## The unit blocks no one's lines.
const NEVER_BLOCKS_SIGHT := &"never_blocks_sight"
