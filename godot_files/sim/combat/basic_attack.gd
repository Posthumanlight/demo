class_name BasicAttack
extends RefCounted
## The built-in Attack every unit has (docs/design/attacks-and-damage.md §1). The only place its
## definition lives; the ability system will replace it with data.
##   - range = attack_range; range 1 is melee, anything longer is ranged;
##   - ranged attacks need line of sight, melee attacks don't;
##   - tags [attack] + [melee] or [ranged];
##   - damage = attack × count (100 %);
##   - consumes_action and ends_turn (move then attack, HOMM3-like).


static func profile_for(unit: BattleUnit) -> AttackProfile:
	var reach := unit.stats.value(StatIds.ATTACK_RANGE)
	var melee := reach <= 1
	var tags: Array[StringName] = [CombatTags.ATTACK, CombatTags.MELEE if melee else CombatTags.RANGED]
	var profile := AttackProfile.new(reach, melee, not melee, tags, StatIds.ATTACK)
	profile.consumes_action = true
	profile.ends_turn = true
	return profile
