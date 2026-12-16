class_name MapGenContext
extends RefCounted
## The state of one generation attempt (procedural-battle-maps.md §5): the request and preset, the attempt's
## random generator, the canvas and what the steps have worked out so far. Plain data; the steps write it, the
## measurer and the checks read it.

var request: MapGenRequest
var preset: MapGenPreset
var random: MapGenRandom
var canvas: MapCanvas
var symmetry: MapSymmetry
## Per deploy slot (slot 0 = W): the zone's cells, an Array[Vector2i].
var zones: Array = []
## Per deploy slot: the cells where the zone opens onto the field, an Array[Vector2i].
var exits: Array = []
var lane_count := 0
## Per lane: its centre line, an Array[Vector2i] from exits[0][i] to the opposite exit (see LaneStep). Under
## POINT lane n-1-i is derived from lane i, and its path midpoint is not always the image of lane i's: use
## `sites` for the lane sites, never path midpoints.
var lanes: Array = []
## Per lane (written by LaneStep): the gap width of its barrier crossings and choke lines: rolled from
## `chokes.width`, then raised to `max_footprint` where keep_big_route / !narrow_lanes_ok ask for it. A gap
## centred on a cell the symmetry reverses (the POINT centre), or a barrier crossing whose run passes one, is this
## + 1 when this is even (LaneStep doc).
var choke_gaps: Array[int] = []
## Row-major by site tile.
var sites: Array[GeneratedSite] = []
## Site picks SitePlacer had to skip (no candidate, or no valid tile in its draws); copied into the metrics.
var skipped_site_picks := 0
## True when no slot placed a site and LaneStep placed the centre cell instead (SitePlacer.place_centre_fallback);
## copied into the metrics.
var centre_fallback_site := false
## The noise-driven fill values of the free cells (row-major), kept so a re-threshold repair needs no new noise.
var fill_values := PackedInt32Array()
## The fill weights the FREE cells were dealt with (TerrainRole -> percent): FillStep copies the preset's, and a
## re-threshold repair nudges this copy. The preset itself is shared data and is never changed.
var fill_weights: Dictionary[int, int] = {}
## The latest measurement of this context: MapGenerator sets it before each repair round, for the repairs that
## steer by it (add lane, re-threshold). Null until measured.
var metrics: MapMetrics
## Per key (a metrics-reading repair): the `metrics` object it last acted on (MapRepair.first_use_of_metrics).
var metrics_acted: Dictionary[StringName, MapMetrics] = {}


func max_footprint() -> int:
	return request.max_footprint


func size() -> Vector2i:
	return canvas.size


## The west deploy zone's depth in columns: the first column after it (0 without a zone). SitePlacer's depth
## origin `d0`, and the column DeepenZoneRepair and AddLaneRepair start from.
func zone_depth() -> int:
	var column := 0
	if zones.size() > 0:
		for cell: Vector2i in zones[0]:
			column = maxi(column, cell.x + 1)
	return column
