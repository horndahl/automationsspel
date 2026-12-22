shader_type spatial;
// Mark: gräs med brus, jord kring malmfält, betong i garaget och vid lastkajen, svagt rutnät.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(56.0, 36.0);
uniform vec2 world_origin = vec2(0.0, 0.0);
uniform vec3 snow = vec3(0.0, 0.0, 0.0); // isfältets mitt (x, z) och snöns radie
uniform sampler2D wear : filter_linear, repeat_disable; // r = hur hårt marken är sliten: byggnader och band
uniform float grid_k = 0.14; // rutnätets styrka: tydligt med ett byggverktyg i handen, annars nästan borta
varying vec3 wp;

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

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float nn = n(p * 0.35) * 0.6 + n(p * 1.7) * 0.3 + n(p * 6.0) * 0.1;
	// Dämpad mossgrön bas ger kontrast åt verkstadens ljusa linjaler och beslag.
	vec3 grass = mix(vec3(0.065, 0.148, 0.072), vec3(0.196, 0.300, 0.126), nn);
	// stora fält av torrare och mossigare gräs, och små fläckar av bar jord
	float macro = n(p * 0.045 + vec2(7.3, 2.1));
	float macro2 = n(p * 0.11 + vec2(31.0, 12.0));
	grass = mix(grass, vec3(0.255, 0.274, 0.107), smoothstep(0.55, 0.85, macro) * 0.6);
	grass = mix(grass, vec3(0.058, 0.156, 0.102), smoothstep(0.6, 0.9, macro2) * 0.55);
	float bare = smoothstep(0.72, 0.8, n(p * 0.5 + vec2(3.0, 9.0))) * smoothstep(0.5, 0.7, macro);
	grass = mix(grass, vec3(0.30, 0.25, 0.17), bare * 0.7);
	grass *= 0.92 + 0.16 * n(p * 9.0);
	vec2 q = p - world_origin;
	vec4 m = texture(mask, q / world_size);
	vec3 dirt = mix(vec3(0.27, 0.21, 0.15), vec3(0.38, 0.31, 0.22), n(p * 3.0));
	vec3 c = mix(grass, dirt, smoothstep(0.1, 0.6, m.g));
	c = mix(c, dirt * 0.75, smoothstep(0.3, 0.9, m.r));
	// sliten mark: packad jord och grus under och runt det som är byggt, med ojämn kant ut i gräset
	vec2 uv = q / world_size;
	vec2 tx = 0.6 / world_size;
	float w = texture(wear, uv).r * 0.5 + (texture(wear, uv + vec2(tx.x, 0.0)).r + texture(wear, uv - vec2(tx.x, 0.0)).r
		+ texture(wear, uv + vec2(0.0, tx.y)).r + texture(wear, uv - vec2(0.0, tx.y)).r) * 0.125;
	w += (n(p * 2.3 + vec2(11.0, 5.0)) - 0.5) * 0.32 + (n(p * 7.0) - 0.5) * 0.12;
	float wk = smoothstep(0.2, 0.52, w);
	vec3 worn = mix(vec3(0.21, 0.17, 0.13), vec3(0.33, 0.28, 0.21), n(p * 4.0) * 0.7 + h(floor(p * 14.0)) * 0.3);
	c = mix(c, worn, wk * 0.88);
	// gräset gulnar lite i kanten mot det slitna
	c = mix(c, c * vec3(1.12, 1.04, 0.78), smoothstep(0.02, 0.2, w) * (1.0 - wk) * 0.6);
	// snön runt isfältet: ojämn kant, blå skuggor i drivorna och bar is närmast malmen
	if (snow.z > 0.0) {
		float sd = distance(p, snow.xy) + (n(p * 0.11 + vec2(4.0, 17.0)) - 0.5) * 12.0;
		float sk = 1.0 - smoothstep(snow.z * 0.75, snow.z, sd);
		vec3 sn = mix(vec3(0.42, 0.49, 0.60), vec3(0.62, 0.65, 0.69), n(p * 0.25) * 0.55 + n(p * 1.3) * 0.3 + n(p * 5.0) * 0.15);
		sn = mix(sn, vec3(0.30, 0.47, 0.60), smoothstep(0.3, 0.9, m.g) * 0.85);
		c = mix(c, sn, sk * (0.85 + 0.15 * n(p * 5.0)));
	}
	// Prefabricerade tvåmetersplattor. Ljus gjutkant, mörk fog och korn
	// ligger under byggrutnätet. Tona bort finstilen på avstånd.
	float px = max(fwidth(p.x), fwidth(p.y));
	if (m.b > 0.44) {
		vec2 edge = 1.0 - abs(mod(p, 2.0) - 1.0);
		float d = min(edge.x, edge.y);
		float seam = 1.0 - smoothstep(0.005, 0.018 + px, d);
		float lip = 1.0 - smoothstep(0.024, 0.045 + px, d);
		float slab = h(floor(p * 0.5));
		float grit = n(p * 18.0);
		vec3 conc = mix(vec3(0.175, 0.186, 0.195), vec3(0.31, 0.322, 0.322),
			0.42 * slab + 0.36 * nn + 0.22 * grit);
		conc *= (1.0 + (0.18 * lip - 0.63 * seam) * min(1.0, 0.03 / px));
		conc *= 1.0 - 0.26 * wk;
		c = mix(c, conc, smoothstep(0.45, 0.55, m.b));
	}
	bool inside = q.x > 0.0 && q.y > 0.0 && q.x < world_size.x && q.y < world_size.y;
	vec2 g = abs(fract(p) - 0.5);
	float grid = smoothstep(0.48 - 0.5 * px, 0.5, max(g.x, g.y)) * min(1.0, 0.04 / px);
	c *= inside ? 1.0 - grid * grid_k : 0.8;
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
