shader_type spatial;
render_mode cull_disabled;

// Sjön och stranden delar yta. Positionerna är i världens koordinater,
// även där två intilliggande delar av landskapet möts.
varying vec2 world_xz;

void vertex() {
	world_xz = VERTEX.xz;
}

#include "res://shaders/meadow.gdshaderinc"

// Olika riktningar på vågorna gör att de inte följer byggrutorna.
vec2 slant(vec2 p) {
	return vec2(0.8 * p.x - 0.6 * p.y, 0.6 * p.x + 0.8 * p.y);
}

float waves(vec2 p, float detail) {
	float t = TIME;
	vec2 q = slant(p);
	float w = n(q * 0.23 + vec2(t * 0.05, t * 0.03)) * 0.5;
	w += n(p * vec2(0.48, 0.85) + vec2(-t * 0.11, t * 0.07)) * 0.3;
	w += mix(0.5, n(slant(q) * vec2(1.3, 2.2) + vec2(t * 0.21, -t * 0.17)), detail) * 0.2;
	return w * 2.0 - 1.0 + 0.2 * sin(q.y * 1.25 + t * 0.8 + w * 8.0);
}

void fragment() {
	vec2 p = world_xz;
	// Korrigera den linjära interpoleringen på båda sidor om diagonalen.
	// Korrektionen är noll på alla fyra kanter och exakt i rutornas mitt.
	vec2 f = fract(p - 0.5);
	float d = UV.x + UV.y * min(f.x, f.y) * (1.0 - max(f.x, f.y));
	vec2 q = slant(p);
	float dist = clamp(d / 0.021, -6.0, 12.0);
	// En liten, mjuk variation som aldrig kan flytta stranden över en pumpanslutning.
	dist += (n(q * 0.75) - 0.5) * 0.16 + (n(p * 1.9) - 0.5) * 0.045;
	float px = max(fwidth(p.x), fwidth(p.y));
	float detail = 1.0 - smoothstep(0.05, 0.27, px);
	// Skärmderivatan styr bara kantutjämningen, aldrig strandens läge.
	float aa = clamp(fwidth(dist) * 0.65, 0.035, 0.23);
	float water = smoothstep(-aa, aa, dist);
	vec3 col = vec3(0.0);
	vec3 normal = vec3(0.0, 1.0, 0.0);
	if (dist < aa) {
		float width = 0.87 + 0.54 * n(p * 0.45 + vec2(21.0, 4.0)) + 0.18 * n(q * 2.5);
		if (-dist > width) {
			discard;
		}
		float up = clamp(-dist / width, 0.0, 1.0);
		vec3 wet = vec3(0.149, 0.116, 0.077);
		vec3 dry = vec3(0.358, 0.272, 0.175);
		col = mix(wet, dry, smoothstep(0.0, 0.52, up)) * (0.9 + 0.2 * n(q * 5.0));
		float pebble = smoothstep(0.68, 0.8, n(q * 9.0 + vec2(5.0, 1.0)));
		col = mix(col, vec3(0.30, 0.30, 0.29), pebble * 0.45 * (1.0 - smoothstep(0.025, 0.095, px)));
		float grass = smoothstep(0.45, 0.96, up + 0.09 * (n(p * 3.0) - 0.5));
		float nn = n(p * 0.35) * 0.6 + n(p * 1.7) * 0.3 + n(p * 6.0) * 0.1;
		col = mix(col, meadow(p, nn), grass);
	}
	if (dist > -aa) {
		float wave = waves(p, detail);
		float depth = smoothstep(0.0, 0.045, d);
		vec3 surface = mix(vec3(0.047, 0.259, 0.297), vec3(0.018, 0.092, 0.158), depth);
		surface *= 1.0 + 0.24 * wave;
		surface = mix(surface, vec3(0.50, 0.58, 0.46), (1.0 - smoothstep(0.0, 0.64, dist)) * 0.48);
		surface += vec3(0.065, 0.116, 0.12) * smoothstep(0.22, 0.66, wave);
		// Smala reflexer som bryts och försvinner i krusningarna.
		float glint = n(vec2(p.x * 0.93, p.y * 6.7 + 4.0 * wave) + vec2(TIME * 0.16, TIME * 0.38));
		surface += vec3(0.29, 0.37, 0.4) * smoothstep(0.82, 0.97, glint) * smoothstep(0.04, 0.40, wave) * detail;
		// Skum vid vattenlinjen och en svag krusning en bit ut.
		if (dist < 1.6) {
			float lap = 0.5 + 0.5 * sin(TIME * 0.9 + n(q * 0.35) * 6.0);
			float edge = 0.09 + 0.10 * lap;
			float foam = (1.0 - smoothstep(0.0, edge + aa, dist)) * (0.5 + 0.5 * n(q * 2.2 + vec2(TIME * 0.4, 0.0)));
			float ring = 0.74 + 0.35 * lap;
			foam += (1.0 - smoothstep(0.0, 0.12 + aa, abs(dist - ring))) * 0.26 * n(p * 2.0 - vec2(0.0, TIME * 0.3));
			surface = mix(surface, vec3(0.54, 0.65, 0.66), foam * 0.49);
		}
		col = mix(col, surface, water);
		float dx = waves(p + vec2(0.15, 0.0), detail) - wave;
		float dz = waves(p + vec2(0.0, 0.15), detail) - wave;
		normal.xz = -vec2(dx, dz) * (1.1 + 0.55 * detail) * water;
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.7 + 0.25 * smoothstep(0.0, 0.45, -dist), 0.41 - 0.058 * detail, water);
	SPECULAR = mix(0.15, 0.32, water);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
