shader_type spatial;
// Bergen. Färgen i hörnen är stenens ton (ljusare högre upp, mossa på hyllorna). Längst ner går
// berget över i samma gräs som marken, längs en ojämn linje, så att foten inte syns som en kant.
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.22;
varying vec3 wp;
varying vec3 wn;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = wp.xz;
	// samma gräs som i ground.gdshader
	float nn = n(p * 0.35) * 0.6 + n(p * 1.7) * 0.3 + n(p * 6.0) * 0.1;
	vec3 grass = mix(vec3(0.16, 0.27, 0.11), vec3(0.30, 0.42, 0.17), nn);
	float macro = n(p * 0.045 + vec2(7.3, 2.1));
	float macro2 = n(p * 0.11 + vec2(31.0, 12.0));
	grass = mix(grass, vec3(0.36, 0.38, 0.16), smoothstep(0.55, 0.85, macro) * 0.6);
	grass = mix(grass, vec3(0.11, 0.22, 0.12), smoothstep(0.6, 0.9, macro2) * 0.55);
	float bare = smoothstep(0.72, 0.8, n(p * 0.5 + vec2(3.0, 9.0))) * smoothstep(0.5, 0.7, macro);
	grass = mix(grass, vec3(0.30, 0.25, 0.17), bare * 0.7);
	grass *= 0.92 + 0.16 * n(p * 9.0);
	// stenen, lagd på från tre håll
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	vec3 t = texture(rock_tex, wp.zy * tex_scale).rgb * bw.x + texture(rock_tex, wp.xz * tex_scale).rgb * bw.y + texture(rock_tex, wp.xy * tex_scale).rgb * bw.z;
	vec3 rock = COLOR.rgb * t * (0.9 + 0.2 * n(p * 2.3 + wp.y * 1.7));
	// gräset klättrar olika högt på olika ställen, och högre där det är flackt
	float climb = 0.25 + 0.9 * n(p * 0.6 + vec2(11.0, 5.0)) + 0.5 * smoothstep(0.75, 0.98, wn.y);
	float k = smoothstep(0.0, 1.0, (wp.y - 0.05) / climb + (n(p * 3.1) - 0.5) * 0.35);
	ALBEDO = mix(grass, rock, k);
	ROUGHNESS = 0.95;
}
