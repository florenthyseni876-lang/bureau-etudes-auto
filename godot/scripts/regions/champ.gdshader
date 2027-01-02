// Champs de la campagne : couleur et type par sommet (COLOR.a : 0 pré, 0,5 céréales, 1 labour), sillons selon x monde.
shader_type spatial;

#include "res://scripts/monde/grain_sol.gdshaderinc"

varying vec2 pm;

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1, 0)), f.x), mix(hasard(i + vec2(0, 1)), hasard(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float t = COLOR.a;
	float pas = mix(0.55, 1.1, step(0.75, t));
	float u = pm.y / pas;
	float net = 1.0 - smoothstep(0.2, 0.6, fwidth(u));
	float rang = sin(u * 6.2832) * step(0.25, t) * net;
	c *= 1.0 + rang * mix(0.14, 0.32, step(0.75, t));
	// traces de roues du tracteur tous les 18 m, taches plus sèches
	float voie = abs(mod(pm.y, 18.0) - 9.0);
	c *= 1.0 - 0.25 * step(0.25, t) * (1.0 - smoothstep(0.2, 0.35, abs(voie - 0.9)));
	c *= 0.86 + 0.18 * bruit(pm * 0.045) + 0.12 * bruit(pm * 0.6);
	vec2 fp = fwidth(pm);
	float pixel = max(fp.x, fp.y);
	float pres = gs_pres(pixel);
	if (t < 0.25) {
		c = gs_plaques(c, pm) * gs_brins(pm, pres);          // pré
	} else if (t < 0.75) {
		// épis serrés dans le rang, et nappes que le vent a couchées
		float epis = gs_bruit(pm * vec2(11.0, 30.0)) * 0.55 + gs_bruit(pm * vec2(37.0, 43.0)) * 0.45;
		c *= 1.0 + (epis - 0.5) * 0.95 * (1.0 - smoothstep(0.015, 0.07, pixel));
		c *= mix(1.0, 0.84, smoothstep(0.5, 0.75, gs_bruit(pm * vec2(0.11, 0.2))));
	} else {
		// mottes : la crête du sillon s'effrite, le creux reste sombre
		float mottes = gs_bruit(pm * 5.5) * 0.5 + gs_bruit(pm * 17.0) * 0.5;
		c *= 1.0 + (mottes - 0.5) * 1.0 * (1.0 - smoothstep(0.02, 0.1, pixel));
	}
	ALBEDO = c;
	ROUGHNESS = 0.97;
	SPECULAR = 0.1;
}
