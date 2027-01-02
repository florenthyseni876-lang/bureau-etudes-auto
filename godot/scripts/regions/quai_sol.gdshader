// Sol industriel du port : dalles de béton de 6 m aux joints sombres, réparations d'enrobé, taches d'huile, traces de
// pneus, flaques qui reflètent le ciel. Projection monde : une seule grande face.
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
	vec2 d = pm / 6.0;
	vec2 cel = floor(d);
	vec2 f = abs(fract(d) - 0.5);
	float id = hasard(cel);
	float large = bruit(pm * 0.035) * 0.6 + bruit(pm * 0.11) * 0.4;
	float grain = bruit(pm * 3.0) * 0.5 + bruit(pm * 13.0) * 0.5;
	vec3 c = vec3(0.235, 0.228, 0.212) * (0.84 + 0.26 * id) * (0.84 + 0.28 * large) * (0.9 + 0.16 * grain);
	// zones refaites en enrobé, par blocs de deux dalles
	float refait = step(0.88, hasard(floor(d * 0.5) + 17.0));
	c = mix(c, vec3(0.135, 0.135, 0.137) * (0.85 + 0.3 * grain), refait);
	// joints, estompés au loin
	float net = 1.0 - smoothstep(0.02, 0.12, fwidth(d.x) + fwidth(d.y));
	float joint = smoothstep(0.488, 0.494, max(f.x, f.y)) * (1.0 - refait) * net;
	c = mix(c, vec3(0.05, 0.05, 0.048), joint * 0.85);
	// herbe qui pousse dans les joints, par endroits
	float touffe = smoothstep(0.455, 0.492, max(f.x, f.y)) * smoothstep(0.55, 0.75, bruit(pm * 0.07 + 90.0)) * smoothstep(0.45, 0.65, gs_bruit(pm * 5.0));
	c = mix(c, vec3(0.09, 0.15, 0.04) * (0.7 + 0.6 * grain), touffe * (1.0 - refait) * net);
	// marquages usés : couloir jaune tous les 72 m, aires de dépose numérotées par blocs de 36 m
	float use = 0.35 + 0.65 * smoothstep(0.3, 0.6, gs_bruit(pm * 1.7));
	vec2 pix = fwidth(pm);
	float couloir = min(abs(mod(pm.x, 72.0) - 33.0), abs(mod(pm.x, 72.0) - 39.0));
	c = mix(c, vec3(0.5, 0.34, 0.03), 0.75 * use * (1.0 - smoothstep(0.07, 0.07 + pix.x, couloir)));
	vec2 bloc = floor(pm / 36.0);
	if (hasard(bloc + 5.0) > 0.58) {
		vec2 q = pm - bloc * 36.0 - vec2(6.0, 10.0);          // 24 m de large, 14 m de profondeur, une place tous les 4 m
		if (q.x > -0.1 && q.x < 24.1 && q.y > -0.1 && q.y < 14.1) {
			float ligne = min(min(abs(q.y), abs(q.y - 14.0)), abs(mod(q.x + 2.0, 4.0) - 2.0));
			c = mix(c, vec3(0.5, 0.5, 0.47), 0.7 * use * (1.0 - smoothstep(0.06, 0.06 + max(pix.x, pix.y), ligne)));
		}
	}
	// fissures fines et taches d'huile
	float fissure = 1.0 - smoothstep(0.0, 0.03, abs(bruit(pm * 0.42 + 31.0) - 0.5));
	c *= 1.0 - 0.35 * fissure * net * step(0.55, id);
	c *= 1.0 - 0.3 * smoothstep(0.76, 0.9, bruit(pm * 0.3 + 5.0));
	// traces de pneus : deux bandes sinueuses
	float tr = abs(mod(pm.y + 3.0 * sin(pm.x * 0.03), 23.0) - 11.5);
	c *= 1.0 - 0.16 * (1.0 - smoothstep(0.1, 0.28, abs(tr - 0.85)));
	// flaques
	float eau = smoothstep(0.735, 0.765, bruit(pm * 0.075 + 60.0) * 0.72 + bruit(pm * 0.31) * 0.28);
	c = mix(c, c * 0.5, eau);
	ALBEDO = c;
	ROUGHNESS = mix(0.93, 0.06, eau);
	SPECULAR = mix(0.3, 0.7, eau);
}
