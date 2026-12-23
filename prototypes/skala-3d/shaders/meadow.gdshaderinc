// Samma hörn ska ge exakt samma ton i båda intilliggande fälten, även långt
// från origo. Heltalsblandning undviker avrundning i stora sinusargument.
float h(vec2 p) {
	uvec2 v = uvec2(ivec2(p));
	uint k = v.x * 1597334677u + v.y * 3812015801u;
	k = (k ^ (k >> 16u)) * 2246822519u;
	return float(k ^ (k >> 13u)) * (1.0 / 4294967296.0);
}
float n(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Samma mossfläckar i gräset och i strandens överkant. Arbeta i
// världskoordinater även där de streamade rutorna möter varandra.
vec3 meadow(vec2 p, float nn) {
	float macro = n(p * 0.045 + vec2(7.3, 2.1));
	float cool = n(p * 0.11 + vec2(31.0, 12.0));
	float turf = nn * 0.84 + macro * 0.26 - cool * 0.1;
	float fleck = n(p * 8.5);
	vec3 moss = mix(vec3(0.040, 0.104, 0.066), vec3(0.155, 0.242, 0.091), smoothstep(0.12, 0.77, turf));
	float hay = smoothstep(0.61, 0.91, turf + 0.09 * fleck);
	moss = mix(moss, vec3(0.259, 0.29, 0.103), hay * 0.61);
	// Torra öar har en bruten, ljus kant och dämpad jord i mitten.
	float bald = n(p * 0.43 + vec2(3.0, 9.0)) + 0.09 * fleck + 0.06 * nn;
	float arid = smoothstep(0.48, 0.77, macro);
	moss = mix(moss, vec3(0.225, 0.216, 0.112), smoothstep(0.73, 0.90, bald) * arid);
	moss = mix(moss, vec3(0.202, 0.155, 0.096), smoothstep(0.86, 0.93, bald) * arid);
	return moss * (0.90 + 0.20 * fleck);
}
