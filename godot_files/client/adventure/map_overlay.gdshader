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
uniform float region_fill;
// Impassable land keeps this share of the region's tint.
uniform float ridge_share = 0.55;
uniform vec4 territory_line : source_color = vec4(0.05, 0.05, 0.08, 0.85);
// Widths in tiles, on each side of the border.
uniform float territory_width = 0.16;
uniform float region_width = 0.24;
// Lines never get thinner than this on screen.
uniform float territory_px = 1.75;
uniform float region_px = 3.0;
// Region borders are drawn in the region's colour, darkened to this share.
uniform float region_line_share = 0.45;
// The borders are this strong up close and full at `full_fill`, the tint of the strategic look (WorldLook.FULL_TINT). On
// impassable land they start at nothing: there the mountain or the river is the border.
uniform float close_borders = 0.85;
uniform float full_fill;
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

// A colour with its own opacity laid over what is drawn so far.
vec4 over(vec4 below, vec3 color, float alpha) {
	float a = alpha + below.a * (1.0 - alpha);
	return vec4(a > 0.0 ? mix(below.rgb, color, alpha / a) : below.rgb, a);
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
	float borders = mix(me.b > 0 ? close_borders : 0.0, 1.0, clamp(region_fill / full_fill, 0.0, 1.0));
	thin *= borders;
	thick *= borders;
	float grid = show_grid && me.b > 0 ? grid_line(local, px, grid_width_px, grid_fade_px) * grid_color.a : 0.0;
	grid *= 1.0 - max(thin, thick);  // a border replaces the grid line it lies on
	vec4 color = over(vec4(region, fill), grid_color.rgb, grid);
	color = over(color, territory_line.rgb, thin * territory_line.a);
	color = over(color, region * region_line_share, thick);  // each region draws its own half
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
