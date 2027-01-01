// Témoin des pleins phares : un projecteur et ses rayons, bleu, lumineux par lui-même.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.55, 1.0);
	// réflecteur : demi-ellipse à droite ; rayons : cinq traits horizontaux à gauche
	float d = length((p - vec2(0.08, 0.0)) / vec2(0.52, 0.4));
	bool lampe = p.x > 0.08 && d < 1.0;
	bool rayon = p.x < 0.0 && p.x > -0.62 && abs(p.y) < 0.4 && abs(fract(p.y * 5.0 + 0.5) - 0.5) < 0.22;
	if (!(lampe || rayon)) {
		discard;
	}
	ALBEDO = vec3(0.05, 0.25, 1.0) * 2.2;
}
