class_name TerritoryPlan
extends RefCounted
## One future territory.

## Region index.
var region := 0
var is_city := false
## The tile it grows from and must stay connected to.
var seat := Vector2i.ZERO
## Walkable tiles it should end up with.
var target := 0
## Its city or control node, once placed.
var node: AdventureObject
