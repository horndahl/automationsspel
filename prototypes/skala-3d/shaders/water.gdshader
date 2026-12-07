shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Sjöarnas yta och stranden runt dem. UV.x är vattenfältet i hörnen: över noll är det vatten, grunt och
// ljust närmast land och djupt längre in. Strax under noll är det strand: en remsa sand som ritas av samma nät.
// Fältet räknas om till meter från strandlinjen, så att skum och sand är lika breda vare sig sjön är
// långgrund eller brant, och linjen får en ojämn kant så att den inte följer rutorna.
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
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wpos.xz;
	// meter från strandlinjen: fältet delat med hur fort det ändras per meter
	float per_px = max(length(dFdx(p)), length(dFdy(p)));
	float grad = length(vec2(dFdx(d), dFdy(d))) / max(per_px, 0.00001);
	float dist = clamp(d / max(grad, 0.003), -6.0, 12.0);
	// linjen vandrar några decimeter ut och in, så att den inte blir rak mellan rutornas hörn
	dist += (n(p * 0.7 + vec2(3.0, 8.0)) - 0.5) * 0.7 + (n(p * 2.9) - 0.5) * 0.18;
	if (dist < 0.0) {
		// stranden: blöt och mörk närmast vattnet, torr och ljus längre upp, med småsten
		float width = 0.75 + 0.6 * n(p * 0.45 + vec2(21.0, 4.0)) + 0.25 * n(p * 3.7);
		if (-dist > width) {
			discard;
		}
		float up = clamp(-dist / width, 0.0, 1.0);
		vec3 wet = vec3(0.27, 0.23, 0.16);
		vec3 dry = vec3(0.47, 0.41, 0.27);
		vec3 sand = mix(wet, dry, smoothstep(0.05, 0.55, up)) * (0.9 + 0.2 * n(p * 6.0));
		float pebble = smoothstep(0.68, 0.78, n(p * 11.0 + vec2(5.0, 1.0)));
		sand = mix(sand, vec3(0.30, 0.30, 0.29), pebble * 0.5);
		// längst upp växer gräset in i sanden
		sand = mix(sand, vec3(0.26, 0.36, 0.15), smoothstep(0.7, 1.0, up) * (0.4 + 0.5 * n(p * 4.3)));
		ALBEDO = sand;
		ROUGHNESS = mix(0.7, 0.95, smoothstep(0.0, 0.4, up));
		METALLIC = 0.0;
		SPECULAR = 0.15;
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	} else {
	float wave = waves(p);
	float shallow = 1.0 - smoothstep(0.0, 0.035, d); // djupet går efter fältet, som är jämnt över hela sjön
	vec3 deep = vec3(0.06, 0.24, 0.42);
	vec3 shore = vec3(0.30, 0.62, 0.68);
	vec3 col = mix(deep, shore, shallow) * (1.0 + 0.3 * wave);
	// närmast land syns sandbottnen genom vattnet
	col = mix(col, vec3(0.50, 0.58, 0.46), (1.0 - smoothstep(0.0, 0.55, dist)) * 0.7);
	// små ljusa krusningar på vågtopparna
	col += vec3(0.10, 0.14, 0.15) * smoothstep(0.15, 0.6, wave);
	// skummet: en smal rand som slår in mot stranden och drar sig tillbaka, och en svagare rand längre ut
	float lap = 0.5 + 0.5 * sin(TIME * 0.9 + n(p * 0.35) * 6.0);
	float edge = 0.10 + 0.16 * lap;
	float foam = (1.0 - smoothstep(edge * 0.4, edge, dist)) * (0.55 + 0.45 * n(p * 3.1 + vec2(TIME * 0.4, 0.0)));
	float ring = 0.75 + 0.35 * lap;
	foam += (1.0 - smoothstep(0.0, 0.12, abs(dist - ring))) * 0.35 * n(p * 2.3 - vec2(0.0, TIME * 0.3));
	ALBEDO = mix(col, vec3(0.80, 0.86, 0.88), clamp(foam, 0.0, 0.85));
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
}
