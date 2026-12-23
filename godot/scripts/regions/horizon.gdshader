// Collines à l'horizon : couleur du brouillard un peu assombrie et bleutée ; COLOR.r = 1 pour le premier rang, plus sombre.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 teinte : source_color = vec3(0.6, 0.7, 0.8);

void fragment() {
	ALBEDO = teinte * mix(0.9, 0.8, COLOR.r);
}
