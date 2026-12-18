shader_type spatial;
// Ett underlag för alla bänkstorlekar. Träets ådring, skärmattans kant
// och slagskuggan ligger i skivans lokala mått, även när kameran vrids.
uniform vec2 board_half = vec2(6.39, 5.39);
varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}

float grain(float x) {
	return fract(52.982 * fract(floor(x) * 0.06711));
}

void fragment() {
	vec2 gap = abs(p) - board_half;
	float dist = length(max(gap, vec2(0.0)));
	float px = max(fwidth(p.x), fwidth(p.y));
	float plank = (p.y + 0.3) / 2.85;
	float id = grain(plank);
	float wave = p.y * 24.0 + id * 24.0 + 1.5 * sin(p.x * 0.53 + p.y) + 2.2 * sin(p.x * 0.21 + p.y * 2.7);
	float fibers = (sin(wave) + 0.56 * sin(1.7 * wave)) * (1.0 - smoothstep(0.028, 0.102, px));
	float seam = min(fract(plank), 1.0 - fract(plank)) * 2.85;
	float joint = 1.0 - smoothstep(0.009, 0.019 + px, seam);
	vec3 wood = vec3(0.124, 0.068, 0.041) * (0.87 + id * 0.21 + fibers * 0.05);
	wood *= 1.0 - joint * 0.59 * min(1.0, 0.03 / px);
	// En skärmatta med rundade hörn och en tunn, nedtonad kantlinje.
	vec3 mat = vec3(0.021, 0.049, 0.064);
	float stitch = 1.0 - smoothstep(0.009, 0.014 + px, abs(dist - 0.46));
	mat += vec3(0.061, 0.079, 0.086) * stitch * min(1.0, 0.024 / px);
	vec3 surface = mix(mat, wood, smoothstep(0.56 - px, 0.56 + px, dist));
	surface *= 0.39 + 0.61 * smoothstep(0.0, 0.33, dist);
	surface *= 1.0 - 0.64 * smoothstep(1.5, 9.0, dist);
	ALBEDO = surface;
	ROUGHNESS = 0.92;
}
