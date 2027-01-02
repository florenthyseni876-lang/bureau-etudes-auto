// Relief de la Corniche : prés, pelouse alpine, roche à strates, éboulis et neige selon l'altitude et la pente.
shader_type spatial;

#include "res://scripts/monde/grain_sol.gdshaderinc"

varying vec3 pm;
varying vec3 nm;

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
	nm = NORMAL;
}

void fragment() {
	vec3 n = normalize(nm);
	float pente = 1.0 - n.y;
	float g = bruit(pm.xz * 0.05) * 0.6 + bruit(pm.xz * 0.22) * 0.4;
	float fin = bruit(pm.xz * 1.3);
	vec3 pre = mix(vec3(0.115, 0.25, 0.055), vec3(0.17, 0.3, 0.075), g) * (0.85 + 0.3 * fin);
	vec3 alpe = mix(vec3(0.2, 0.27, 0.09), vec3(0.27, 0.27, 0.14), g) * (0.85 + 0.3 * fin);
	// au pied du relief, exactement l'herbe du sol (sol.gdshader) : on ne voit pas où l'un commence
	vec3 sol = mix(vec3(0.13, 0.25, 0.05), vec3(0.20, 0.33, 0.08), bruit(pm.xz * 0.35)) * (0.85 + 0.25 * bruit(pm.xz * 2.3)) * 0.874 * parcelle(pm.xz);
	pre = mix(sol, pre, smoothstep(1.0, 9.0, pm.y));
	vec2 fp = fwidth(pm.xz);
	float pres = gs_pres(max(fp.x, fp.y));
	pre = gs_plaques(pre, pm.xz) * gs_brins(pm.xz, pres);
	alpe *= gs_brins(pm.xz + 7.0, pres);
	// strates inclinées, cassées par le bruit
	float h = pm.y + pm.x * 0.12 + g * 9.0;
	float strate = 0.5 + 0.5 * sin(h * 0.9) * (1.0 - smoothstep(0.4, 1.4, fwidth(h * 0.9)));
	vec3 roche = mix(vec3(0.165, 0.153, 0.135), vec3(0.265, 0.248, 0.215), strate) * (0.75 + 0.5 * bruit(vec2(pm.x + pm.z, pm.y) * 0.5));
	vec3 c = mix(pre, alpe, smoothstep(18.0, 42.0, pm.y + g * 14.0));
	float r = max(smoothstep(0.2, 0.36, pente + (g - 0.5) * 0.16), smoothstep(58.0, 84.0, pm.y + (g - 0.5) * 30.0));
	c = mix(c, roche, r);
	float neige = smoothstep(104.0, 126.0, pm.y + (g - 0.5) * 36.0) * (1.0 - smoothstep(0.38, 0.6, pente));
	c = mix(c, vec3(0.86, 0.89, 0.95), neige);
	ALBEDO = c;
	ROUGHNESS = mix(0.97, 0.6, neige);
	SPECULAR = 0.15;
}
