class_name PassiveAbilities
extends RefCounted
## Installs an actor type's passive abilities when an actor (unit or commander) is built
## (docs/design/abilities.md §7.1, via ActorParts.build): each modifier goes onto the stat block with the
## ability's source ("ability:<id>"), and its granted tags are added to the actor's tags. Construction, not a
## change in battle: once the actor exists, its stats change only through StatChangeService.
## Works on the parts (stat block, tags) rather than BattleActor, so the actor scripts don't form a cycle.


static func install(abilities: Array[AbilityDef], stats: StatBlock, tags: ActorTags) -> void:
	for ability in abilities:
		if ability.kind != AbilityDef.Kind.PASSIVE:
			continue
		install_modifiers(ability.modifiers, ability.source_id(), stats)
		if not ability.granted_tags.is_empty():
			tags.grant(ability.source_id(), ability.granted_tags)


## Also what talents do to a hero's map stats (AdventureHero).
static func install_modifiers(modifiers: Array[StatModifierDef], source: StringName, stats: StatBlock) -> void:
	for def in modifiers:
		stats.add_modifier(def.to_runtime(stats.registry(), source, 0))
