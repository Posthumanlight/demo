class_name StructureCheck
extends WorldCheck
## The rules every adventure map must follow.


func problems(map: AdventureMapDef, _metrics: WorldMetrics, _template: WorldTemplate,
		rules: AdventureRules) -> PackedStringArray:
	return AdventureMapValidator.validate(map, rules)
