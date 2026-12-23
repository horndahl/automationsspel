shader_type spatial;
// Mark: gräs med brus, jord kring malmfält, betong i garaget och vid lastkajen, svagt rutnät.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(56.0, 36.0);
uniform vec2 world_origin = vec2(0.0, 0.0);
uniform vec3 snow = vec3(0.0, 0.0, 0.0); // isfältets mitt (x, z) och snöns radie
uniform sampler2D wear : filter_linear, repeat_disable; // r = hur hårt marken är sliten: byggnader och band
uniform float grid_k = 0.14; // rutnätets styrka: tydligt med ett byggverktyg i handen, annars nästan borta
varying vec3 wp;

#include "res://shaders/meadow.gdshaderinc"
#include "res://shaders/tracks.gdshaderinc"

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float nn = n(p * 0.35) * 0.6 + n(p * 1.7) * 0.3 + n(p * 6.0) * 0.1;
	vec3 grass = meadow(p, nn);
	vec2 q = p - world_origin;
	vec4 m = texture(mask, q / world_size);
	float grit = n(p * 3.0);
	vec3 dirt = mix(vec3(0.175, 0.123, 0.083), vec3(0.308, 0.231, 0.173), grit);
	m.g += (grit - 0.5) * 0.23;
	vec3 c = mix(grass, dirt, smoothstep(0.1, 0.6, m.g));
	c = mix(c, dirt * 0.75, smoothstep(0.3, 0.9, m.r));
	// sliten mark: packad jord och grus under och runt det som är byggt, med ojämn kant ut i gräset
	vec2 uv = q / world_size;
	vec2 tx = 0.6 / world_size;
	float w = texture(wear, uv).r * 0.5 + (texture(wear, uv + vec2(tx.x, 0.0)).r + texture(wear, uv - vec2(tx.x, 0.0)).r
		+ texture(wear, uv + vec2(0.0, tx.y)).r + texture(wear, uv - vec2(0.0, tx.y)).r) * 0.125;
	w += (n(p * 2.3 + vec2(11.0, 5.0)) - 0.5) * 0.32 + (n(p * 7.0) - 0.5) * 0.12;
	float wk = smoothstep(0.2, 0.52, w);
	vec3 worn = mix(vec3(0.132, 0.096, 0.068), vec3(0.29, 0.23, 0.157), n(p * 4.0) * 0.7 + h(floor(p * 14.0)) * 0.3);
	// Grus vid den packade kanten och en mörk kontaktskugga vid fundamenten.
	float gravel = smoothstep(0.76, 0.89, n(p * 9.5)) * wk;
	worn = mix(worn, vec3(0.39, 0.342, 0.29), gravel * 0.72);
	c = mix(c, worn, wk * 0.94);
	c *= 1.0 - 0.25 * smoothstep(0.52, 0.92, w);
	// gräset gulnar lite i kanten mot det slitna
	c = mix(c, c * vec3(1.12, 1.04, 0.78), smoothstep(0.02, 0.2, w) * (1.0 - wk) * 0.6);
	float track = traffic(p) * (0.86 + 0.29 * grit);
	// Ett första varv trycker ner gräset. Först vid återkommande
	// trafik syns den bara jorden. Betongen ligger ovanpå.
	c *= 1.0 - 0.31 * smoothstep(0.0, 0.38, track);
	c = mix(c, worn * 0.77, smoothstep(0.08, 0.94, track));
	// snön runt isfältet: ojämn kant, blå skuggor i drivorna och bar is närmast malmen
	if (snow.z > 0.0) {
		float sd = distance(p, snow.xy) + (n(p * 0.11 + vec2(4.0, 17.0)) - 0.5) * 12.0;
		float sk = 1.0 - smoothstep(snow.z * 0.75, snow.z, sd);
		vec3 sn = mix(vec3(0.42, 0.49, 0.60), vec3(0.62, 0.65, 0.69), n(p * 0.25) * 0.55 + n(p * 1.3) * 0.3 + n(p * 5.0) * 0.15);
		sn = mix(sn, vec3(0.30, 0.47, 0.60), smoothstep(0.3, 0.9, m.g) * 0.85);
		c = mix(c, sn * (1.0 - 0.26 * track), sk * (0.85 + 0.15 * n(p * 5.0)));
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
		float grain = n(p * 18.0);
		vec3 conc = mix(vec3(0.175, 0.186, 0.195), vec3(0.31, 0.322, 0.322),
			0.42 * slab + 0.36 * nn + 0.22 * grain);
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
