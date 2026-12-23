shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/tracks.gdshaderinc"
// Vind vid marken. Stråna sitter fast vid roten och böjer sig mest i toppen.
varying vec3 tint;

void vertex() {
	vec3 pos = MODEL_MATRIX[3].xyz;
	float bend = sin(TIME * 1.65 + pos.x * 0.64 + pos.z * 0.41) * 0.68
		+ sin(TIME * 2.9 + pos.x * 1.23 - pos.z * 0.56) * 0.24;
	float height = VERTEX.y;
	VERTEX.y *= 1.0 - 0.96 * smoothstep(0.09, 0.55, traffic(pos.xz));
	VERTEX.xz += vec2(0.13, 0.06) * bend * height * smoothstep(0.0, 0.23, height);
	// Alla delar i samma tuva delar en instans. Stjälkarna förblir gröna.
	vec3 stem = mix(vec3(0.08, 0.19, 0.045), COLOR.rgb, COLOR.a);
	tint = stem * mix(0.47, 1.44, UV.y);
	if (UV.x > 0.5) { tint = COLOR.rgb; }
	if (UV.x > 1.5) { tint = vec3(0.85, 0.38, 0.025); }
	if (UV.x > 2.5) { tint = vec3(0.19, 0.075, 0.031); }
}

void fragment() {
	ALBEDO = tint;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.96;
}
