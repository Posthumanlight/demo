class_name PassiveAbilities
extends RefCounted
## Installs a unit type's passive abilities when a unit is built (docs/design/abilities.md §7.1):
## each modifier goes onto the stat block with the ability's source ("ability:<id>"), and its granted tags
## are added to the unit's tags. Construction, not a change in battle: once the unit exists, its stats
## change only through StatChangeService.
## Works on the parts (stat block, tags) rather than BattleUnit, so the unit script doesn't form a cycle.


static func install(abilities: Array[AbilityDef], stats: StatBlock, tags: UnitTags) -> void:
	for ability in abilities:
		if ability.kind != AbilityDef.Kind.PASSIVE:
			continue
		var source := ability.source_id()
		for def in ability.modifiers:
			stats.add_modifier(def.to_runtime(stats.registry(), source, 0))
		if not ability.granted_tags.is_empty():
			tags.grant(source, ability.granted_tags)
