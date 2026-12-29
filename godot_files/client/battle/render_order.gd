class_name RenderOrder
extends RefCounted
## Render priorities of the battle's transparent things (docs/design/combat-ui.md §1.4). Godot draws transparent
## objects by render priority first and only then back to front by distance, measured per object (its AABB centre):
## the overlay is one quad over the whole board and each see-through terrain is one MultiMesh, so distance sorting
## alone would order them against labels and effects by the board's centre, not by what is really in front.
##
##   OVERLAY (-3)        the highlight overlay: before every other transparent thing, which all stands above it
##   MARK_UNDER (-2)     marks on the ground (GroundMark) that lie under others: the disc of the selected hero
##   MARK (-1)           the other marks on the ground: rings and flat icons, over the highlights
##   SEE_THROUGH (0)     see-through blocks (forest): always after the overlay, so they tint the highlights and marks
##                       under them; depth-sorted with the other default-priority transparent things (VFX pieces)
##   LABEL_OUTLINE (1)   world labels' outlines
##   LABEL (2)           world labels (unit and site labels, damage popups): last, so no block or highlight tints
##                       them. They already ignore depth (they show over walls and figures), so this matches.
##   TOKEN (3, 4)        hero tokens in the adventure map's strategic look and the letter on them: over the names

const OVERLAY := -3
const MARK_UNDER := -2
const MARK := -1
const SEE_THROUGH := 0
const LABEL_OUTLINE := 1
const LABEL := 2
const TOKEN := 3


## Makes `label` a world label: billboarded, never hidden by depth, drawn after the board's overlay and blocks.
static func world_label(label: Label3D) -> void:
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = LABEL
	label.outline_render_priority = LABEL_OUTLINE
