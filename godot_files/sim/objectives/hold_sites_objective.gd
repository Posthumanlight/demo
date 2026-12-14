class_name HoldSitesObjective
extends ObjectiveDef
## Primary: scores vp per site owned by the side's alliance at each round end (objectives-and-victory.md §3.2).
## Allied sides with this primary each score for the same sites.


static func create(p_id: StringName, p_display_name: String, p_vp: int) -> HoldSitesObjective:
	var o := new()
	o.id = p_id
	o.display_name = p_display_name
	o.category = Category.PRIMARY
	o.vp = p_vp
	return o


func on_round_end(ctx: RefCounted, mission: RefCounted) -> int:
	return vp * (ctx as ObjectiveContext).alliance_site_count((mission as Mission).side)
