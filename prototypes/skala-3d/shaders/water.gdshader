shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Sjöarnas yta. UV.x är vattenfältet i hörnen: under noll är det land och ritas inte,
// strax över noll är det grunt (ljust, med skum i kanten), längre in är det djupt.

void fragment() {
	float d = UV.x;
	if (d < 0.0) {
		discard;
	}
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(wpos.x * 1.7 + TIME * 0.9) * sin(wpos.z * 1.3 - TIME * 0.7);
	float shallow = 1.0 - smoothstep(0.0, 0.035, d);
	vec3 deep = vec3(0.06, 0.24, 0.42);
	vec3 shore = vec3(0.30, 0.62, 0.68);
	vec3 col = mix(deep, shore, shallow) + vec3(0.03) * wave;
	float foam = (1.0 - smoothstep(0.0, 0.006, d)) * (0.6 + 0.4 * sin(TIME * 1.5 + wpos.x * 3.0 + wpos.z * 2.0));
	ALBEDO = mix(col, vec3(0.92, 0.96, 0.98), clamp(foam, 0.0, 1.0));
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	NORMAL_MAP = vec3(0.5 + 0.06 * wave, 0.5 + 0.06 * sin(wpos.x * 2.1 - TIME), 1.0);
}
