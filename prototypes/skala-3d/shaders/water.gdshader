shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Sjöarnas yta. UV.x är vattenfältet i hörnen: under noll är det land och ritas inte,
// strax över noll är det grunt (ljust, med skum i kanten), längre in är det djupt.
// Vågorna är brus som driver åt olika håll i tre storlekar, så att ytan inte får något rutmönster.

float h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float n(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}

// vattenytans höjd, ungefär -1..1
float waves(vec2 p) {
	float t = TIME;
	float w = n(p * 0.23 + vec2(t * 0.05, t * 0.03)) * 0.5;
	w += n(p * vec2(0.55, 0.8) + vec2(-t * 0.11, t * 0.07)) * 0.3;
	w += n(p * 1.9 + vec2(t * 0.21, -t * 0.17)) * 0.2;
	// smala ränder som drar snett över ytan ger vågkammar
	w += (sin(p.x * 0.9 + p.y * 0.5 + t * 0.8 + w * 9.0) * 0.5 + 0.5) * 0.25 - 0.125;
	return w * 2.0 - 1.0;
}

void fragment() {
	float d = UV.x;
	if (d < 0.0) {
		discard;
	}
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wpos.xz;
	float wave = waves(p);
	float shallow = 1.0 - smoothstep(0.0, 0.035, d);
	vec3 deep = vec3(0.06, 0.24, 0.42);
	vec3 shore = vec3(0.30, 0.62, 0.68);
	vec3 col = mix(deep, shore, shallow) * (1.0 + 0.3 * wave);
	// små ljusa krusningar på vågtopparna
	col += vec3(0.10, 0.14, 0.15) * smoothstep(0.15, 0.6, wave);
	float foam = (1.0 - smoothstep(0.0, 0.006 + 0.002 * wave, d)) * (0.65 + 0.35 * n(p * 2.5 + vec2(TIME * 0.4, 0.0)));
	ALBEDO = mix(col, vec3(0.92, 0.96, 0.98), clamp(foam, 0.0, 1.0));
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	// ytan lutar efter vågorna
	float e = 0.15;
	float dx = waves(p + vec2(e, 0.0)) - wave;
	float dz = waves(p + vec2(0.0, e)) - wave;
	vec3 wn = normalize(vec3(-dx * 2.0, 1.0, -dz * 2.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
