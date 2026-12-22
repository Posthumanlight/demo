class_name WorldGenRequest
extends RefCounted
## What to generate. The same request always gives the same map (for one WorldGenerator.GENERATOR_VERSION).

var template: WorldTemplate
var seed := 0


static func create(p_template: WorldTemplate, p_seed: int) -> WorldGenRequest:
	var out := new()
	out.template = p_template
	out.seed = p_seed
	return out
