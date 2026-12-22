class_name WorldGenRequest
extends RefCounted
## What to generate. The same request always gives the same map (for one WorldGenerator.GENERATOR_VERSION).

var template: WorldTemplate
var seed := 0
## Set by `cancel`; the generator looks at it before every step.
var is_cancelled := false


static func create(p_template: WorldTemplate, p_seed: int) -> WorldGenRequest:
	var out := new()
	out.template = p_template
	out.seed = p_seed
	return out


## Makes a running generation (on another thread) fail at its next step.
func cancel() -> void:
	is_cancelled = true
