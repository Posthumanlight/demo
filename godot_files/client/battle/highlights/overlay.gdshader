// Highlight overlay (docs/design/combat-ui.md §1-2): the grid lines, every highlight layer and the board edge,
// drawn on one flat quad over the board (OverlaySurface; UV in cell space, 0..width x 0..height).
//
// `cells` is the per-cell data texture (HighlightGrid.to_image): R = layer bits 0-7, G = layer bits 8-15,
// B = footprint key (0 = none). Bit i = layer i of the HighlightTheme, in draw order (later = on top).
// The per-layer look comes in the uniform arrays (always 16 entries, HighlightTheme.MAX_LAYERS).
//
// Blending: everything is composited "over" in premultiplied alpha inside the shader (grid, then the layers in
// theme order, then the board edge); the result is un-premultiplied at the end, so ALBEDO / ALPHA are straight
// alpha, which is what blend_mix expects.
//
// Compatibility renderer: GLSL ES 3.0 only (texelFetch, int bit ops, fwidth, uniform arrays).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

const int MAX_LAYERS = 16;
const int KIND_FOOTPRINT = 1;
const int PATTERN_HATCH = 1;
const int PATTERN_DOTS = 2;
// Hatch stripes per cell (along the diagonal), dot radius (fraction of a cell), pulse speed (rad/s).
const float HATCH_FREQUENCY = 4.0;
const float DOT_RADIUS = 0.12;
const float PULSE_SPEED = 4.0;
// Outlines never get thinner than this on screen, so they survive zooming out.
const float MIN_EDGE_PX = 1.5;

uniform sampler2D cells : filter_nearest;
uniform ivec2 grid_size;
uniform int layer_count;
uniform vec4 fill[16] : source_color;
uniform vec4 edge[16] : source_color;
uniform float edge_width[16];
uniform int kind[16];
uniform int pattern[16];
uniform vec4 pattern_color[16] : source_color;
uniform int pulse[16];
uniform vec4 grid_color : source_color;
uniform float grid_width_px = 1.0;
uniform vec2 grid_fade_px = vec2(6.0, 14.0);
uniform vec4 border_color : source_color;
uniform float border_width = 0.05;

// x = layer bits, y = footprint key; zero outside the board.
ivec2 fetch_cell(ivec2 cell) {
	if (cell.x < 0 || cell.y < 0 || cell.x >= grid_size.x || cell.y >= grid_size.y) {
		return ivec2(0);
	}
	ivec4 v = ivec4(round(texelFetch(cells, cell, 0) * 255.0));
	return ivec2(v.r | (v.g << 8), v.b);
}

// The side towards `next` is an outline: the neighbour is not in the layer, or (footprint layers) belongs to
// another unit.
bool is_open(ivec2 next, int bit, bool footprint, int key) {
	if ((next.x & bit) == 0) {
		return true;
	}
	return footprint && next.y != key;
}

// Coverage of an inset band `width` wide along a side, `dist` from it; `px` = one screen pixel in cell units.
float band(float dist, float width, float px) {
	float w = max(width, px * MIN_EDGE_PX);
	return 1.0 - smoothstep(w - px * 0.5, w + px * 0.5, dist);
}

// `top` (straight alpha, scaled by `coverage`) over `under` (premultiplied); returns premultiplied.
vec4 over(vec4 top, float coverage, vec4 under) {
	float a = clamp(top.a * coverage, 0.0, 1.0);
	return vec4(top.rgb * a, a) + under * (1.0 - a);
}

void fragment() {
	vec2 uv = UV;
	// Every derivative is taken here, in uniform control flow: inside the per-cell branch below, lanes of a pixel
	// quad straddling a highlighted cell's border are inactive and derivatives are undefined (GLSL ES 3.00).
	vec2 px = fwidth(uv);  // one screen pixel, in cells, along x and y
	float diagonal = (uv.x + uv.y) * HATCH_FREQUENCY;
	float hatch_aa = fwidth(diagonal);
	ivec2 cell = clamp(ivec2(floor(uv)), ivec2(0), grid_size - ivec2(1));
	vec2 local = uv - vec2(cell);
	// Distance to the cell's left, right, top and bottom sides.
	vec4 dist = vec4(local.x, 1.0 - local.x, local.y, 1.0 - local.y);

	vec4 acc = vec4(0.0);

	// Grid: a thin line on every cell side (each cell draws its half), faded out as cells get small on screen.
	vec2 line_px = min(local, vec2(1.0) - local) / px;
	float line = 1.0 - smoothstep(grid_width_px * 0.5 - 0.5, grid_width_px * 0.5 + 0.5, min(line_px.x, line_px.y));
	float cell_px = 1.0 / max(px.x, px.y);
	acc = over(grid_color, line * smoothstep(grid_fade_px.x, grid_fade_px.y, cell_px), acc);

	ivec2 me = fetch_cell(cell);
	if (me.x != 0) {
		ivec2 left = fetch_cell(cell + ivec2(-1, 0));
		ivec2 right = fetch_cell(cell + ivec2(1, 0));
		ivec2 up = fetch_cell(cell + ivec2(0, -1));
		ivec2 down = fetch_cell(cell + ivec2(0, 1));
		float wave = 0.65 + 0.35 * sin(TIME * PULSE_SPEED);
		vec2 centre = local - vec2(0.5);
		float dot_cover = 1.0 - smoothstep(DOT_RADIUS - max(px.x, px.y), DOT_RADIUS + max(px.x, px.y), length(centre));
		float tri = abs(fract(diagonal) - 0.5);  // 0..0.5, slope 1: half of every period is a stripe
		float hatch_cover = smoothstep(0.25 - hatch_aa * 0.5, 0.25 + hatch_aa * 0.5, tri);

		for (int i = 0; i < MAX_LAYERS; i++) {
			if (i >= layer_count) {
				break;
			}
			int bit = 1 << i;
			if ((me.x & bit) == 0) {
				continue;
			}
			vec4 layer = over(fill[i], 1.0, vec4(0.0));
			if (pattern[i] == PATTERN_HATCH) {
				layer = over(pattern_color[i], hatch_cover, layer);
			} else if (pattern[i] == PATTERN_DOTS) {
				layer = over(pattern_color[i], dot_cover, layer);
			}
			if (edge_width[i] > 0.0) {
				bool footprint = kind[i] == KIND_FOOTPRINT;
				float e = 0.0;
				if (is_open(left, bit, footprint, me.y)) { e = max(e, band(dist.x, edge_width[i], px.x)); }
				if (is_open(right, bit, footprint, me.y)) { e = max(e, band(dist.y, edge_width[i], px.x)); }
				if (is_open(up, bit, footprint, me.y)) { e = max(e, band(dist.z, edge_width[i], px.y)); }
				if (is_open(down, bit, footprint, me.y)) { e = max(e, band(dist.w, edge_width[i], px.y)); }
				layer = over(edge[i], e, layer);
			}
			if (pulse[i] != 0) {
				layer *= wave;  // premultiplied: fades colour and alpha together
			}
			acc = layer + acc * (1.0 - layer.a);
		}
	}

	// Board edge: a stronger band on the outer side of the border cells.
	float to_edge = min(min(uv.x, float(grid_size.x) - uv.x), min(uv.y, float(grid_size.y) - uv.y));
	acc = over(border_color, band(to_edge, border_width, max(px.x, px.y)), acc);

	ALBEDO = acc.a > 0.0001 ? acc.rgb / acc.a : vec3(0.0);
	ALPHA = acc.a;
}
