// The land of the adventure map (docs/strategic design/world-map-view.md §4, docs/art/strategic-map-graphics.md): blended
// ground layers, roads and water, from one pixel per tile. World units are tiles.
//
// `tiles` (TerrainTiles): R = ground layer, G = road, B = water depth. The meshes have no normals: flat land points up,
// mountains (everything above the ground) get flat facets from the derivatives of the position.
//
// Compatibility renderer: GLSL ES 3.0 only. Derivatives are taken before any branch; textures inside branches are read
// with textureGrad.
shader_type spatial;
render_mode diffuse_lambert;

uniform sampler2DArray layers : source_color, filter_linear_mipmap, repeat_enable;
// Three independent smooth noises.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D tiles : filter_linear, repeat_disable;  // smooth for the water's depth; texelFetch reads single pixels
uniform float depth_steps = 64.0;
uniform ivec2 map_size;
// The land fades out over this many tiles beyond the map.
uniform float margin = 4.0;
uniform vec3 edge_color : source_color = vec3(0.10, 0.12, 0.15);
uniform int road_layer = 7;
// Tiles until a texture repeats.
uniform float repeat_tiles = 6.0;
// How far noise moves the border between two kinds of ground, and how much their painted height decides there.
uniform float border_wobble = 0.55;
uniform float height_share = 0.35;
uniform float blend = 0.15;
uniform float road_half_width = 0.28;
// How hard the edges between a mountain's facets look: 0 = as flat land, 1 = fully.
uniform float facet_share = 0.7;
uniform vec3 shallow_color : source_color = vec3(0.20, 0.42, 0.47);
uniform vec3 deep_color : source_color = vec3(0.05, 0.17, 0.28);
uniform vec3 foam_color : source_color = vec3(0.66, 0.74, 0.74);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

vec4 tile_at(ivec2 cell) {
	return round(texelFetch(tiles, clamp(cell, ivec2(0), map_size - 1), 0) * 255.0);
}

bool is_road(ivec2 cell) {
	return tile_at(cell).g > 0.0;
}

float to_segment(vec2 p, vec2 a, vec2 b) {
	vec2 along = b - a;
	return length(p - a - along * clamp(dot(p - a, along) / dot(along, along), 0.0, 1.0));
}

// Distance in tiles to the lines that join the middles of road tiles. A diagonal counts only when there is no way around
// its corner, so a bend of three tiles is one line.
float to_road(vec2 p) {
	ivec2 c = ivec2(floor(p));
	vec2 f = fract(p);
	bool a = is_road(c);
	bool b = is_road(c + ivec2(1, 0));
	bool d = is_road(c + ivec2(0, 1));
	bool e = is_road(c + ivec2(1, 1));
	float dist = 9.0;
	if (a) { dist = min(dist, length(f)); }
	if (b) { dist = min(dist, length(f - vec2(1.0, 0.0))); }
	if (d) { dist = min(dist, length(f - vec2(0.0, 1.0))); }
	if (e) { dist = min(dist, length(f - vec2(1.0, 1.0))); }
	if (a && b) { dist = min(dist, f.y); }
	if (d && e) { dist = min(dist, 1.0 - f.y); }
	if (a && d) { dist = min(dist, f.x); }
	if (b && e) { dist = min(dist, 1.0 - f.x); }
	if (a && e && !b && !d) { dist = min(dist, to_segment(f, vec2(0.0), vec2(1.0))); }
	if (b && d && !a && !e) { dist = min(dist, to_segment(f, vec2(1.0, 0.0), vec2(0.0, 1.0))); }
	return dist;
}

void fragment() {
	// Slopes are painted from the side, flat land from above.
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	facet *= dot(facet, VIEW) < 0.0 ? -1.0 : 1.0;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 slope = (INV_VIEW_MATRIX * vec4(facet, 0.0)).xyz;
	bool raised = world.y > 0.001;
	// The texture's place, and how it changes to the next pixel right and down: on steep rock from the side it is seen from.
	vec3 right = dFdx(world);
	vec3 down = dFdy(world);
	vec2 uv = world.xz;
	vec2 dx = right.xz;
	vec2 dy = down.xz;
	if (raised && slope.y < 0.75) {
		bool faces_x = abs(slope.x) > abs(slope.z);
		uv = faces_x ? world.zy : world.xy;
		dx = faces_x ? right.zy : right.xy;
		dy = faces_x ? down.zy : down.xy;
	}
	uv /= repeat_tiles;
	dx /= repeat_tiles;
	dy /= repeat_tiles;
	vec3 wobble = texture(noise, world.xz * 0.11).rgb - 0.5;
	float patches = texture(noise, world.xz * 0.017).r - 0.5;

	// The 4 nearest tiles: their share by distance plus the height painted into their layer. The strongest win.
	vec2 p = world.xz - 0.5 + wobble.rg * border_wobble * 2.0;
	ivec2 cell = ivec2(floor(p));
	vec2 f = smoothstep(0.15, 0.85, fract(p));
	float share[4] = float[4]((1.0 - f.x) * (1.0 - f.y), f.x * (1.0 - f.y), (1.0 - f.x) * f.y, f.x * f.y);
	int id[4];
	for (int i = 0; i < 4; i++) {
		id[i] = int(tile_at(cell + ivec2(i & 1, i >> 1)).r);
		for (int j = 0; j < i; j++) {
			if (id[j] == id[i] && share[j] > 0.0) {
				share[j] += share[i];  // the same ground twice is read once
				share[i] = 0.0;
			}
		}
	}
	vec4 painted[4];
	float strength[4];
	float strongest = 0.0;
	for (int i = 0; i < 4; i++) {
		painted[i] = vec4(0.0);
		strength[i] = 0.0;
		if (share[i] > 0.01) {
			painted[i] = textureGrad(layers, vec3(uv, float(id[i])), dx, dy);
			strength[i] = share[i] + height_share * painted[i].a;
			strongest = max(strongest, strength[i]);
		}
	}
	vec3 color = vec3(0.0);
	float total = 0.0;
	for (int i = 0; i < 4; i++) {
		float part = max(strength[i] - strongest + blend, 0.0);
		color += painted[i].rgb * part;
		total += part;
	}
	color /= max(total, 0.0001);
	color *= 1.0 + patches * 0.5;  // large, faint patches hide that the textures repeat

	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	NORMAL = up;
	if (raised) {
		NORMAL = normalize(mix(up, facet, facet_share));
		color *= mix(0.95, 1.35, smoothstep(0.3, 3.0, world.y));  // peaks catch the light
	} else {
		float road = to_road(world.xz - 0.5 + wobble.gb * 0.35);
		if (road < road_half_width * 2.0) {
			vec4 strip = textureGrad(layers, vec3(uv, float(road_layer)), dx, dy);
			float edge = road + (0.5 - strip.a) * 0.12;
			color = mix(strip.rgb, color, smoothstep(road_half_width - 0.05, road_half_width + 0.05, edge));
		}
		float depth = textureLod(tiles, (world.xz + wobble.rg * 0.5) / vec2(map_size), 0.0).b * 255.0 / depth_steps;
		color *= mix(1.0, 0.5, smoothstep(0.12, 0.42, depth));  // the wet, shaded bank
		float water = smoothstep(0.38, 0.44, depth);
		if (water > 0.0) {
			vec2 waves = textureLod(noise, world.xz * 0.15 + TIME * 0.02, 0.0).rg
					- textureLod(noise, world.xz * 0.21 - TIME * 0.017, 0.0).rg;
			vec3 surface = mix(shallow_color, deep_color, smoothstep(0.5, 2.2, depth)) * (1.0 + waves.x * 0.5);
			surface = mix(foam_color, surface, smoothstep(0.42, 0.58, depth + waves.y * 0.15));
			color = mix(color, surface, water);
			vec3 ripple = normalize(vec3(waves.x * 0.35, 1.0, waves.y * 0.35));
			NORMAL = normalize((VIEW_MATRIX * vec4(mix(vec3(0.0, 1.0, 0.0), ripple, water), 0.0)).xyz);
			SPECULAR = 0.5 * water;
			ROUGHNESS = mix(1.0, 0.25, water);
		}
	}
	vec2 beyond = max(max(-world.xz, world.xz - vec2(map_size)), vec2(0.0));
	ALBEDO = mix(color, edge_color, smoothstep(0.0, margin, max(beyond.x, beyond.y)));
}
