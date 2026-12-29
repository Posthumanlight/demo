// Round marks on the ground (GroundMark): a ring or a disc with an outline and a picture, worked out per pixel on a flat square,
// so it is round and smooth at any zoom. Everything is measured in metres from the middle.
//
// Compatibility renderer: GLSL ES 3.0 only.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// A ring never gets thinner than this on screen, so it survives zooming out (as the highlights' outlines do).
const float MIN_LINE_PX = 1.5;

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 outline_color : source_color = vec4(0.05, 0.05, 0.06, 1.0);
// 0 = a disc.
uniform float inner = 0.0;
uniform float outer = 0.5;
// Width of the outline on every edge; 0 = none.
uniform float outline = 0.0;
uniform sampler2D icon : source_color, filter_linear_mipmap, repeat_disable, hint_default_transparent;
// Side of the picture; 0 = none.
uniform float icon_size = 0.0;

varying vec2 place;

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	float middle = length(place);
	float px = max(length(vec2(dFdx(middle), dFdy(middle))), 1e-5);
	// How far outside the coloured part; negative inside.
	float edge = middle - outer;
	if (inner > 0.0) {
		float half_line = max((outer - inner) * 0.5, px * MIN_LINE_PX * 0.5);
		edge = abs(middle - (outer + inner) * 0.5) - half_line;
	}
	float filled = 1.0 - smoothstep(-0.5 * px, 0.5 * px, edge);
	vec4 mark = vec4(color.rgb, color.a * filled);
	if (outline > 0.0) {
		float whole = 1.0 - smoothstep(-0.5 * px, 0.5 * px, edge - outline);
		mark = mix(outline_color, color, filled);
		mark.a *= whole;
	}
	if (icon_size > 0.0) {
		vec2 uv = place / icon_size + 0.5;
		vec4 picture = texture(icon, uv);
		vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
		mark.rgb = mix(mark.rgb, picture.rgb, picture.a * inside.x * inside.y);
	}
	ALBEDO = mark.rgb;
	ALPHA = mark.a;
}
