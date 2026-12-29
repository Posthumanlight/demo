class_name AdventureHero
extends RefCounted
## A hero on the adventure map: whose it is, where it stands, how far it can still go today, whom it leads and
## what it has learned (docs/strategic design/heroes.md).

var id := 0
var player := 0
var def: HeroDef:
	set(value):
		def = value
		_build_stats()
var cell := Vector2i.ZERO
## Movement points left today.
var moves := 0
var army := HeroArmy.new()
## All it ever gained; only HeroGrowth adds to it.
var experience := 0
## In the order learned.
var talents: Array[StringName] = []

var _rules: AdventureRules
var _stats: StatBlock
## Ids of the objects that work once per hero and have done so for this one.
var _visited: Dictionary[int, bool] = {}


func _init(rules: AdventureRules) -> void:
	_rules = rules


## A stat of HeroStatIds, talents included.
func stat(stat_id: StringName) -> int:
	return _stats.value(stat_id)


## Movement points of a whole day.
func max_moves() -> int:
	return stat(HeroStatIds.MOVEMENT)


func level() -> int:
	return _rules.hero_growth.level_at(experience)


## Levels for which no talent was chosen yet: every level above the first gives one. What there is to choose from is
## TalentOffers' business.
func open_choices() -> int:
	return maxi(0, level() - 1 - talents.size())


## Expects a talent of the rules.
func learn(talent_id: StringName) -> void:
	talents.append(talent_id)
	_build_stats()


func has_visited(object_id: int) -> bool:
	return _visited.has(object_id)


func note_visit(object_id: int) -> void:
	_visited[object_id] = true


func to_dict() -> Dictionary:
	var visited := _visited.keys()
	visited.sort()
	return {"id": id, "player": player, "def": String(def.id), "at": SimCodec.encode_cell(cell), "moves": moves,
			"army": army.to_list(), "experience": experience,
			"talents": talents.map(func(talent: StringName) -> String: return String(talent)), "visited": visited}


static func read(reader: JsonReader, map: AdventureMapDef, rules: AdventureRules) -> AdventureHero:
	var out := new(rules)
	out.id = reader.int_field("id", 1, 1 << 30)
	out.player = reader.int_field("player", 1, AdventureRegion.MAX_PLAYERS)
	for talent in reader.texts_field("talents"):
		if rules.talent(talent) == null:
			reader.fail("talents", "unknown talent '%s'" % talent)
		elif out.talents.has(StringName(talent)):
			reader.fail("talents", "'%s' is listed twice" % talent)
		else:
			out.talents.append(StringName(talent))
	var def_id := reader.string_field("def")
	out.def = rules.hero(def_id)
	if out.def == null and def_id != "":
		reader.fail("def", "unknown hero '%s'" % def_id)
	out.cell = reader.cell_field("at", map.size)
	out.moves = reader.int_field("moves", 0, 1 << 30)
	out.army = HeroArmy.read(reader, "army", rules)
	out.experience = reader.int_field("experience", 0, 1 << 50)
	for object_id in reader.ints_field("visited", 1, AdventureObject.MAX_ID):
		out.note_visit(object_id)
	reader.finish()
	return out


## The hero's own values, changed by its talents.
func _build_stats() -> void:
	var registry := _rules.hero_stats
	_stats = StatBlock.new(registry, registry.build_base({HeroStatIds.MOVEMENT: def.movement} if def != null else {}))
	for talent_id in talents:
		var talent := _rules.talent(talent_id)
		PassiveAbilities.install_modifiers(talent.modifiers, talent.source_id(), _stats)
