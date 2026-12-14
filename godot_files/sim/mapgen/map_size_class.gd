class_name MapSizeClass
extends RefCounted
## The generator's map sizes (procedural-battle-maps.md §3.3). All odd, so the symmetry centre is a real cell.

const SMALL := 0
const MEDIUM := 1
const LARGE := 2


static func size_of(cls: int) -> Vector2i:
	match cls:
		MEDIUM:
			return Vector2i(21, 15)
		LARGE:
			return Vector2i(25, 17)
	return Vector2i(17, 13)


static func is_valid(cls: int) -> bool:
	return cls >= SMALL and cls <= LARGE


## The class for the largest alliance deploy area (sum of footprint squares).
static func for_area(max_alliance_area: int) -> int:
	if max_alliance_area <= 20:
		return SMALL
	if max_alliance_area <= 40:
		return MEDIUM
	return LARGE
