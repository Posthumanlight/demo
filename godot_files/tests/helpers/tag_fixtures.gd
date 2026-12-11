class_name TagFixtures
extends RefCounted
## A small, controlled tag catalog for unit tests (independent of data/tags/tag_catalog.tres).
## Contains every CombatTags.REQUIRED tag so it validates.
##   space_marine -> infantry, human; infantry; human; cavalry; veteran; undead; vehicle; walker -> vehicle


static func catalog() -> TagCatalog:
	var defs: Array[TagDef] = []
	for id in CombatTags.REQUIRED:
		defs.append(TagDef.create(id, [], &"ability"))
	defs.append(TagDef.create(&"infantry"))
	defs.append(TagDef.create(&"human"))
	defs.append(TagDef.create(&"cavalry"))
	defs.append(TagDef.create(&"veteran"))
	defs.append(TagDef.create(&"undead"))
	defs.append(TagDef.create(&"vehicle"))
	defs.append(TagDef.create(&"walker", [&"vehicle"]))
	defs.append(TagDef.create(&"space_marine", [&"infantry", &"human"]))
	return TagCatalog.create(defs)


static func registry() -> TagRegistry:
	var r := TagRegistry.create(catalog())
	assert(r.is_ok(), str(r.errors))
	return r.value
