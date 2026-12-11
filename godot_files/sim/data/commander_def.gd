class_name CommanderDef
extends ActorDef
## A commander as authored in data (docs/design/commanders-in-battle.md): one .tres per commander in
## data/commanders/, named <id>.tres. Its stats come from the commander stat catalog
## (data/stats/commander_stat_catalog.tres), not the unit one. Compiled into a CommanderType by
## ActorTypeCompiler (RulesData.commander_types).


static func create(p_id: StringName, p_stats: Dictionary = {}, p_tags: Array[StringName] = [],
		p_parent: CommanderDef = null) -> CommanderDef:
	var d := CommanderDef.new()
	d.id = p_id
	d.display_name = String(p_id).capitalize()
	d.stats.assign(p_stats)
	d.tags = p_tags.duplicate()
	d.parent = p_parent
	return d
