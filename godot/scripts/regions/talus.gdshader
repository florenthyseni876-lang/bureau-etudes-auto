// Talus herbeux des autoroutes : même herbe que le sol (sol.gdshader), plus sèche vers la crête.
shader_type spatial;

#include "res://scripts/monde/grain_sol.gdshaderinc"

varying vec3 pm;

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
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pm.xz + vec2(pm.y * 1.3, 0.0);
	vec3 c = gs_plaques(mix(vec3(0.13, 0.25, 0.05), vec3(0.20, 0.33, 0.08), bruit(p * 0.35)), p) * 0.95 * mix(parcelle(pm.xz), vec3(1.0), smoothstep(0.2, 1.5, pm.y));
	c = mix(c, vec3(0.31, 0.29, 0.12), smoothstep(0.5, 2.2, pm.y) * (0.3 + 0.5 * bruit(p * 0.12)));
	c *= 0.78 + 0.3 * bruit(p * 2.3) + 0.12 * bruit(p * 9.0);
	vec2 fp = fwidth(p);
	c *= gs_brins(p, gs_pres(max(fp.x, fp.y)));
	ALBEDO = c;
	ROUGHNESS = 0.96;
	SPECULAR = 0.15;
}
