class_name AdventureHero
extends RefCounted
## A hero on the adventure map: whose it is, where it stands, how far it can still go today and whom it leads
## (docs/strategic design/heroes.md).

var id := 0
var player := 0
var def: HeroDef
var cell := Vector2i.ZERO
## Movement points left today.
var moves := 0
var army := HeroArmy.new()


## Movement points of a whole day. The one place to ask: talents and items will change it.
func max_moves() -> int:
	return def.movement


func to_dict() -> Dictionary:
	return {"id": id, "player": player, "def": String(def.id), "at": SimCodec.encode_cell(cell), "moves": moves,
			"army": army.to_list()}


static func read(reader: JsonReader, map: AdventureMapDef, rules: AdventureRules) -> AdventureHero:
	var out := new()
	out.id = reader.int_field("id", 1, 1 << 30)
	out.player = reader.int_field("player", 1, AdventureRegion.MAX_PLAYERS)
	var def_id := reader.string_field("def")
	out.def = rules.hero(def_id)
	if out.def == null and def_id != "":
		reader.fail("def", "unknown hero '%s'" % def_id)
	out.cell = reader.cell_field("at", map.size)
	out.moves = reader.int_field("moves", 0, 1 << 30)
	out.army = HeroArmy.read(reader, "army", rules)
	reader.finish()
	return out
