class_name StrikeMark
extends Resource
## One strike of a melee attack clip: when the weapon lands and where it is then. The weapon is the line base -> tip
## (its hit shape), in model units in the model's own space. Measured from the model by tools/measure_unit_contact.gd,
## never by hand (docs/art/unit-models.md); a test compares it with the model.

## Share of the played span (0..1) at which the strike lands.
@export var at: float = 0.5
@export var base: Vector3
@export var tip: Vector3
