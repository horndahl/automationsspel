shader_type spatial;
// Bandets yta: chevroner som rör sig i färdriktningen, 2 rutor/s, med spetsen framåt.
// mode 0 = rakt (framåt är modellens -Z), 1 = högerböj (hörn i (0.5,-0.5)), -1 = vänsterböj (hörn i (-0.5,-0.5)).
uniform int mode = 0;
// Inuti en öppnad kopia följer mönstret kopians verkliga arbetssteg.
uniform float drive = -1.0;
uniform vec3 base : source_color = vec3(0.12, 0.13, 0.15);
uniform vec3 stripe : source_color = vec3(0.30, 0.32, 0.36);
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float along;
	float lateral;
	if (mode == 0) {
		along = -lp.z + 0.5;
		lateral = lp.x;
	} else {
		vec2 corner = vec2(0.5 * float(mode), -0.5);
		vec2 rel = lp.xz - corner;
		float a = atan(rel.y, rel.x);
		if (a < 0.0) { a += 6.2831853; }
		float u = mode == 1 ? (a - 1.5707963) / 1.5707963 : (1.5707963 - a) / 1.5707963;
		// Varje ruta tar lika många spelsteg. Fas och pilspetsar möts i båda skarvarna.
		along = u;
		lateral = length(rel) - 0.5;
	}
	float f = fract((along + abs(lateral) * 0.7) * 3.0 - (drive < 0.0 ? TIME * 6.0 : drive));
	float m = smoothstep(0.0, 0.06, f) * (1.0 - smoothstep(0.3, 0.36, f));
	ALBEDO = mix(base, stripe, m);
	ROUGHNESS = 0.75;
	METALLIC = 0.2;
}
