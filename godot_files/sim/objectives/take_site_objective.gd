class_name TakeSiteObjective
extends ObjectiveDef
## Secondary "Secure {site}" (objectives-and-victory.md §3.3): completed when the mission's side captures the
## site (param `site`, the site id). Dealt for every site the side doesn't own itself, by site id.


static func create(p_id: StringName, p_display_name: String, p_vp: int) -> TakeSiteObjective:
	var o := new()
	o.id = p_id
	o.display_name = p_display_name
	o.category = Category.SECONDARY
	o.vp = p_vp
	return o


func reacts_to() -> Array[StringName]:
	return [SiteCapturedEvent.TYPE]


func on_event(_ctx: RefCounted, mission: RefCounted, event: BattleEvent) -> int:
	if not event is SiteCapturedEvent:
		return 0
	var captured := event as SiteCapturedEvent
	var m := mission as Mission
	var site_id := StringName(String(m.params.get("site", "")))
	return vp if captured.site_id == site_id and captured.side == m.side else 0


func candidates(ctx: RefCounted, side: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for site in (ctx as ObjectiveContext).objectives.sorted_sites():
		if site.owner_side != side:
			out.append({"site": String(site.id)})
	return out
