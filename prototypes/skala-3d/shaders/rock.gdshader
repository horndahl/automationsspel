shader_type spatial;
// Bergen. Färgen i hörnen är stenens ton (ljusare högre upp, mossa på hyllorna). Längst ner går
// berget över i samma gräs som marken, längs en ojämn linje, så att foten inte syns som en kant.
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.22;
varying vec3 wp;
varying vec3 wn;

#include "res://shaders/meadow.gdshaderinc"

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = wp.xz;
	// samma gräs som i ground.gdshader
	float nn = n(p * 0.35) * 0.6 + n(p * 1.7) * 0.3 + n(p * 6.0) * 0.1;
	vec3 grass = meadow(p, nn);
	// stenen, lagd på från tre håll
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= bw.x + bw.y + bw.z;
	vec3 t = texture(rock_tex, wp.zy * tex_scale).rgb * bw.x + texture(rock_tex, wp.xz * tex_scale).rgb * bw.y + texture(rock_tex, wp.xy * tex_scale).rgb * bw.z;
	vec3 rock = COLOR.rgb * t * (0.9 + 0.2 * n(p * 2.3 + wp.y * 1.7));
	// Svaga ljusa stråk i graniten följer bergssidan.
	float vein = abs(fract((wp.x * 0.31 + wp.z * 0.19 + wp.y + 0.32 * nn) * 0.46) - 0.5);
	rock = mix(rock, vec3(0.44, 0.413, 0.372), (1.0 - smoothstep(0.01, 0.063, vein)) * 0.23);
	// gräset klättrar olika högt på olika ställen, och högre där det är flackt
	float climb = 0.25 + 0.9 * n(p * 0.6 + vec2(11.0, 5.0)) + 0.5 * smoothstep(0.75, 0.98, wn.y);
	float k = smoothstep(0.0, 1.0, (wp.y - 0.05) / climb + (n(p * 3.1) - 0.5) * 0.35);
	ALBEDO = mix(grass, rock, k);
	vec3 face = mix(vec3(0.0, 1.0, 0.0), wn, smoothstep(0.0, 0.45, wp.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(face, 0.0)).xyz);
	ROUGHNESS = 0.95;
}
