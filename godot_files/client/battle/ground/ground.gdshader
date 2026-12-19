shader_type spatial;
// The battle ground (docs/design/combat-ui.md §1.3). Lit, receives shadows. A retexture keeps these uniforms.

// One pixel per board cell: the terrain colour.
uniform sampler2D terrain_map : filter_nearest;
uniform ivec2 board_cells;
uniform float cell_size = 1.0;
// Colour of the ground outside the board.
uniform vec4 apron_color = vec4(0.42, 0.55, 0.33, 1.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ivec2 cell = ivec2(floor(world_pos.xz / cell_size));
	bool inside = cell.x >= 0 && cell.y >= 0 && cell.x < board_cells.x && cell.y < board_cells.y;
	vec3 color = apron_color.rgb;
	if (inside) {
		color = texelFetch(terrain_map, cell, 0).rgb;
	}
	// Raw palette values are right here: in the Compatibility renderer this ALBEDO shows as written, which matches
	// the sRGB StandardMaterial3D tiles it replaced (sampled: open 152,188,112 -> 148,185,106; water 57,142,222 -> 46,136,220).
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
