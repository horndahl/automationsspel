shader_type spatial;
render_mode cull_disabled;
// Grästuvor och blommor som vajar i vinden. Färgen per instans kommer från MultiMesh (COLOR).
uniform float wind = 1.0;
varying vec3 tint;

void vertex() {
	tint = COLOR.rgb;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.7 + wp.x * 0.6 + wp.z * 0.4) * 0.5 + sin(TIME * 3.1 + wp.x * 1.3) * 0.2;
	VERTEX.x += sway * 0.06 * wind * VERTEX.y * 3.0;
	VERTEX.z += sway * 0.03 * wind * VERTEX.y * 3.0;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.25);
}
