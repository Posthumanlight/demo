// The tile grid, regions and borders of the adventure map (docs/strategic design/world-map-view.md §3), on one flat quad
// (OverlaySurface; UV in tiles). `cells`: R = territory + 1, G = region + 1, B = walkable.
// Compatibility renderer: GLSL ES 3.0 only.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://client/shaders/grid_lines.gdshaderinc"

uniform sampler2D cells : filter_nearest;
uniform ivec2 map_size;
uniform vec4 region_colors[16] : source_color;
uniform int color_count = 1;
uniform float region_fill = 0.18;
// Impassable land keeps this share of the region's tint.
uniform float ridge_share = 0.55;
uniform vec4 territory_line : source_color = vec4(0.05, 0.05, 0.08, 0.75);
uniform float territory_width = 0.07;
uniform float region_width = 0.24;
// Lines never get thinner than this on screen.
uniform float territory_px = 1.0;
uniform float region_px = 2.5;
// The borders are this faint without a tint and full at the tint of the strategic look. On impassable land they start
// at nothing: there the mountain or the river is the border.
uniform float faint_borders = 0.25;
uniform float full_fill = 0.8;
// The grid, on walkable tiles only.
uniform bool show_grid = true;
uniform vec4 grid_color : source_color = vec4(0.03, 0.04, 0.03, 0.3);
uniform float grid_width_px = 1.0;
uniform vec2 grid_fade_px = vec2(10.0, 24.0);

ivec3 fetch(ivec2 cell) {
	if (cell.x < 0 || cell.y < 0 || cell.x >= map_size.x || cell.y >= map_size.y) {
		return ivec3(0);
	}
	return ivec3(round(texelFetch(cells, cell, 0).rgb * 255.0));
}

float band(float dist, float width, float min_px, float px) {
	float w = max(width, min_px * px);
	return 1.0 - smoothstep(w - px * 0.5, w + px * 0.5, dist);
}

void fragment() {
	vec2 px = fwidth(UV);  // one screen pixel in tiles
	ivec2 cell = clamp(ivec2(floor(UV)), ivec2(0), map_size - ivec2(1));
	vec2 local = UV - vec2(cell);
	ivec3 me = fetch(cell);
	vec3 region = me.g > 0 ? region_colors[(me.g - 1) % color_count].rgb : vec3(0.0);
	float fill = me.g > 0 ? region_fill * (me.b > 0 ? 1.0 : ridge_share) : 0.0;

	float thin = 0.0;
	float thick = 0.0;
	ivec2 sides[4] = ivec2[4](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
	float dist[4] = float[4](local.x, 1.0 - local.x, local.y, 1.0 - local.y);
	for (int i = 0; i < 4; i++) {
		ivec3 other = fetch(cell + sides[i]);
		float pixel = i < 2 ? px.x : px.y;
		if (other.g != me.g) {
			thick = max(thick, band(dist[i], region_width, region_px, pixel));
		} else if (other.r != me.r) {
			thin = max(thin, band(dist[i], territory_width, territory_px, pixel));
		}
	}
	float grid = show_grid && me.b > 0 ? grid_line(local, px, grid_width_px, grid_fade_px) * grid_color.a : 0.0;
	float borders = mix(me.b > 0 ? faint_borders : 0.0, 1.0, clamp(region_fill / full_fill, 0.0, 1.0));
	thin *= borders;
	thick *= borders;
	// Each region draws its own half of a region border, in a strong version of its colour.
	vec4 color = vec4(region, grid + fill * (1.0 - grid));
	color.rgb = color.a > 0.0 ? mix(region, grid_color.rgb, grid / color.a) : region;  // the grid over the tint
	color = mix(color, territory_line, thin * territory_line.a);
	color.a = max(color.a, thin * territory_line.a);
	color.rgb = mix(color.rgb, region * 0.75, thick);
	color.a = max(color.a, thick);
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
