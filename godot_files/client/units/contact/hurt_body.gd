class_name HurtBody
extends Resource
## A model's body as capsules bound to its bones, so melee contact follows the pose (ModelFigure.hit_volume). Entry i
## of each array is one capsule: its bone, its axis in that bone's space and its radius, all in model units. Limbs that
## don't stop a blow (arms, hands, weapons) are left out. Written by tools/measure_unit_contact.gd.

@export var bones: PackedStringArray
@export var from: PackedVector3Array
@export var to: PackedVector3Array
@export var radii: PackedFloat32Array


func size() -> int:
	return bones.size()
