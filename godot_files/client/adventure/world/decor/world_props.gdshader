// The small props of the world map: vertex colours (linear), and light that is softened towards that of flat land, so that
// no side of a tree is black. Compatibility renderer.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform float brightness = 0.8;
// 0 = every facet by its own direction, 1 = lit like the ground.
uniform float softness = 0.45;

void vertex() {
	vec3 up = normalize((inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0)));
	NORMAL = normalize(mix(NORMAL, up, softness));
}

void fragment() {
	ALBEDO = COLOR.rgb * brightness;
	ROUGHNESS = 1.0;
}
