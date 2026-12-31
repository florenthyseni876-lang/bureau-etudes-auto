// Faisceau du repère : colonne de lumière ambrée, franche au pied et effacée vers le haut, plus pâle sur les bords (un volume, pas un
// tube). Teinte soutenue et mélange simple : elle se lit sur un ciel clair, une façade claire, et la nuit.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform float hauteur = 40.0;
uniform float nuit = 0.0;          // plus léger dans le noir, où il se voit de loin

varying float h;

void vertex() {
	h = VERTEX.y / hauteur + 0.5;
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float metres = h * hauteur;
	float loin = smoothstep(60.0, 220.0, length(VERTEX));      // de loin il devient mince : plus franc, plus haut
	float monte = pow(1.0 - h, mix(1.15, 0.6, loin));
	float pied = smoothstep(1.4, 0.0, metres);
	float onde = 0.92 + 0.08 * sin(metres * 1.3 - TIME * 2.4);
	ALBEDO = mix(vec3(1.0, 0.5, 0.0), vec3(1.0, 0.68, 0.12), pied);
	ALPHA = clamp((0.85 * monte * onde + 0.15 * pied) * smoothstep(0.0, mix(0.85, 0.35, loin), face) * (1.0 - 0.4 * nuit), 0.0, 0.9);
}
