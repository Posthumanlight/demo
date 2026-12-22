class_name RegionPlan
extends RefCounted
## One template region on its way to becoming part of a map.

var spec: RegionSpec
## Control nodes, rolled from the spec's range.
var node_count := 0
## The tile it grows from.
var seat := Vector2i.ZERO
