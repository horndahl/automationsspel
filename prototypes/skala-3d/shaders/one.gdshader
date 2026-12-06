shader_type spatial;
// En modell med flera material ritad som en enda yta: färgen ligger i hörnen (sRGB),
// UV2 bär ytans strävhet och metallglans, och färgens alfa säger hur starkt ytan lyser själv.
// Se Models.one_surface. Ett ritanrop per modell i stället för ett per material.

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y;
	EMISSION = c * COLOR.a * 8.0;
}
