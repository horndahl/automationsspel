shader_type sky;
// Himmel med solskiva, mjuka moln som driver långsamt och en dis vid horisonten.
uniform vec3 top_color : source_color = vec3(0.24, 0.43, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.82, 0.90);
uniform vec3 ground_color : source_color = vec3(0.32, 0.36, 0.30);
uniform float cloud_cover = 0.48;
uniform float night = 0.0; // 0 på dagen, 1 mitt i natten

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * n(p); p *= 2.03; a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -1.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(max(up, 0.0), 0.55));
	if (up < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-up * 4.0, 0.0, 1.0));
	}
	// sol
	vec3 sd = LIGHT0_DIRECTION;
	float sdot = max(dot(d, sd), 0.0);
	col += LIGHT0_COLOR * (pow(sdot, 900.0) * 6.0 + pow(sdot, 12.0) * 0.18);
	// stjärnor: glesa punkter som tänds när det blir natt
	if (up > 0.0 && night > 0.01) {
		vec2 sp = d.xz / (up + 0.35) * 90.0;
		vec2 cell = floor(sp);
		float sh = h(cell);
		vec2 off = vec2(h(cell + 7.3), h(cell + 3.1)) - 0.5;
		float star = smoothstep(0.16, 0.0, length(fract(sp) - 0.5 - off * 0.6)) * step(0.93, sh);
		col += vec3(0.9, 0.95, 1.0) * star * night * (0.5 + 0.5 * sin(TIME * (1.0 + sh * 3.0) + sh * 40.0)) * smoothstep(0.0, 0.2, up);
	}
	// moln på ett plan högt upp
	if (up > 0.02) {
		vec2 uv = d.xz / (up + 0.12) * 1.6 + vec2(TIME * 0.006, TIME * 0.003);
		float c = fbm(uv);
		float cov = smoothstep(cloud_cover, cloud_cover + 0.28, c);
		vec3 cc = mix(vec3(0.82, 0.85, 0.9), vec3(1.0), smoothstep(0.4, 0.9, c)) + LIGHT0_COLOR * pow(sdot, 6.0) * 0.25;
		cc *= mix(1.0, 0.16, night);
		col = mix(col, cc, cov * smoothstep(0.02, 0.25, up) * mix(0.9, 0.6, night));
	}
	COLOR = col;
}
