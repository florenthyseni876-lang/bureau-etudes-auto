// Rond de lumière au sol sous un lampadaire trop loin pour la réserve de vraies lumières (Mobilier) : il apparaît quand
// celle-ci s'éteint, et seulement la nuit. `nuit` est réglé par DecorRegion.regler_nuit.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float nuit : hint_range(0.0, 1.0) = 0.0;
uniform float debut = 62.0;       // où la vraie lumière commence à baisser, et sur combien de mètres (Mobilier.suivre_camera)
uniform float fondu = 30.0;
uniform float force = 0.3;
varying float loin;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	loin = smoothstep(debut, debut + fondu, distance(centre.xz, CAMERA_POSITION_WORLD.xz)) * (1.0 - smoothstep(320.0, 520.0, distance(centre, CAMERA_POSITION_WORLD)));
	if (nuit * loin < 0.01) {
		VERTEX = vec3(0.0);   // rien à dessiner : le jour, ou trop près
	}
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = pow(max(0.0, 1.0 - r), 1.7);
	ALBEDO = vec3(1.0, 0.8, 0.55) * k * nuit * loin * force;
}
