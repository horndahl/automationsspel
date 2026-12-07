shader_type spatial;
// En modell med flera material ritad som en enda yta: färgen ligger i hörnen (sRGB),
// UV2 bär ytans strävhet och metallglans, och färgens alfa säger hur starkt ytan lyser själv.
// Se Models.one_surface. Ett ritanrop per modell i stället för ett per material.
// Procedur-triplanar i världskoordinater ger målad metall, kornig betong/tegel och mjuk
// markskugga utan extra texturuppslagningar och utan töjning när containrar skalas.

varying vec3 v_lpos;
varying vec3 v_lnrm;
varying vec3 v_wnrm;
varying float v_wy;

void vertex() {
	vec3 obj_scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	v_lpos = VERTEX * obj_scale;
	v_lnrm = normalize(NORMAL);
	v_wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

float hash2(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// Värdebrus med analytisk derivata: x = värde [0..1], yz = derivata (inga rutblock i normalerna).
vec3 vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	float v = mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
	vec2 grad = du * vec2(
		mix(b - a, d - c, u.y),
		mix(c - a, d - b, u.x)
	);
	return vec3(v, grad);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float emit = COLOR.a;
	float non_emit = 1.0 - smoothstep(0.0, 0.06, emit);
	float rough0 = UV2.x;
	float metal0 = UV2.y;

	// Triplanar viktning i lokala meter (simmar inte på fordon/rotorer och töjs inte vid skalning)
	vec3 ln = normalize(v_lnrm);
	vec3 wn = normalize(v_wnrm);
	vec3 w = abs(ln);
	w = pow(w, vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);

	// Grovt slitage / färgmarmorering (skala ~1,6 m)
	float macro_n =
		vnoise(v_lpos.zy * 1.6).x * w.x +
		vnoise(v_lpos.xz * 1.6).x * w.y +
		vnoise(v_lpos.xy * 1.6).x * w.z;

	// Fint ytkorn med derivata för subtil ytstruktur (skala ~7,5 m)
	vec3 nx = vnoise(v_lpos.zy * 7.5);
	vec3 ny = vnoise(v_lpos.xz * 7.5);
	vec3 nz = vnoise(v_lpos.xy * 7.5);
	float micro_n = nx.x * w.x + ny.x * w.y + nz.x * w.z;

	// Sträva material (betong, tegel, trä) får tydligare korn; målad metall hålls ren och tät
	float grit = mix(0.50, 1.0, smoothstep(0.35, 0.85, rough0));
	float shade = 1.0 + ((macro_n - 0.5) * 0.14 + (micro_n - 0.5) * 0.09) * grit * non_emit;

	// Subtil markkontakt-skugga vid foten (y = 0..0,32) och djupare undersidor
	float ground_ao = mix(0.85, 1.0, smoothstep(-0.02, 0.34, v_wy));
	float down_ao = mix(0.84, 1.0, smoothstep(-0.85, 0.15, wn.y));
	float ao = mix(1.0, ground_ao * down_ao, non_emit);

	ALBEDO = base * shade * ao;
	ROUGHNESS = clamp(rough0 + ((macro_n - 0.5) * 0.16 + (micro_n - 0.5) * 0.09) * non_emit + max(0.0, wn.y) * 0.03, 0.08, 0.98);
	METALLIC = metal0;
	EMISSION = base * emit * 8.0;

	// Subtil ytknagglighet i lokal normal, transformerad till vyrymd utan att simma
	vec3 grad_l =
		vec3(0.0, nx.z, nx.y) * w.x +
		vec3(ny.y, 0.0, ny.z) * w.y +
		vec3(nz.y, nz.z, 0.0) * w.z;
	grad_l -= ln * dot(grad_l, ln);
	float bump_amp = mix(0.032, 0.10, smoothstep(0.35, 0.9, rough0)) * non_emit;
	vec3 grad_w = MODEL_NORMAL_MATRIX * (grad_l * bump_amp);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(grad_w, 0.0)).xyz);
}
