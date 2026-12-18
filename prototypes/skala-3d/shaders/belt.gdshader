shader_type spatial;
// Bandets yta: chevroner som rör sig i färdriktningen, 2 rutor/s, med spetsen framåt.
// mode 0 = rakt (framåt är modellens -Z), 1 = högerböj (hörn i (0.5,-0.5)), -1 = vänsterböj (hörn i (-0.5,-0.5)).
uniform int mode = 0;
uniform bool guide = false;
// GridView ger alla band i samma vy en gemensam fas. Förhandsvisningar använder TIME.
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
	// Filtrera före fract. På så sätt blir också den snäva insidan av
	// en sväng och band i fjärran lugna när kameran rör sig.
	float edge = abs(lateral);
	float phase = (along + edge * 0.7) * 3.0 - (drive < 0.0 ? TIME * 6.0 : drive);
	float px = max(fwidth(phase), 0.04);
	float d = abs(fract(phase + 0.32) - 0.5);
	float arrow = 1.0 - smoothstep(0.145 - 0.5 * px, 0.145 + 0.5 * px, d);
	float edge_px = max(fwidth(lateral), 0.009);
	float shoulder = smoothstep(0.34 - edge_px, 0.37 + edge_px, edge);
	float welt = 1.0 - smoothstep(0.006, 0.012 + edge_px, abs(edge - 0.392));
	float ink = mix(arrow, 0.29, smoothstep(0.28, 0.85, px)) * (1.0 - shoulder);
	vec3 rubber = mix(base * (1.0 + 0.48 * shoulder), stripe, guide ? ink * 0.18 : ink);
	ALBEDO = mix(rubber, stripe * 0.76, welt * min(1.0, 0.025 / edge_px));
	// En svag reflexremsa längs kanten gör även nattens kurvor läsbara.
	EMISSION = stripe * (0.064 * ink + 0.106 * welt);
	ROUGHNESS = 0.83;
	METALLIC = 0.04;
}
