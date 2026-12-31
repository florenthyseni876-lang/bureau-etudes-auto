// Usure de l'enrobé, commune à la ville (sol.gdshader) et aux routes des régions (regions/route.gdshader).
// Repère de la route : l = abscisse, t = écart à l'axe (m). `pas` = taille d'un pixel au sol (m) : chaque détail s'efface avant de
// devenir plus fin qu'un pixel, donc rien ne scintille au loin. Tirages par case de longueurs premières entre elles : le dessin ne se répète pas.

float hasard(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float onde(float x, float graine) {
	float i = floor(x);
	float f = fract(x);
	return mix(hasard(vec2(i, graine)), hasard(vec2(i + 1.0, graine)), f * f * (3.0 - 2.0 * f)) - 0.5;
}

// Trait de demi-largeur w à la distance d, adouci sur un pixel et de plus en plus pâle quand il devient plus fin que lui.
float trait(float d, float w, float pas) {
	return smoothstep(w + pas * 0.7, max(w - pas * 0.7, 0.0), d) * min(1.0, 2.0 * w / pas);
}

// Dedans (1) ou dehors (0) d'un rectangle centré ; d reçoit la distance à son bord.
float plage(vec2 p, vec2 demi, float pas, out float d) {
	vec2 q = abs(p) - demi;
	d = abs(max(q.x, q.y));
	return smoothstep(pas * 0.7, -pas * 0.7, max(q.x, q.y));
}

// Chaussée à voies de 3,5 m : bandes de roulement un peu plus claires, milieu de voie un peu gras.
float roulement(float t) {
	float voie = abs(mod(abs(t), 3.5) - 1.75);
	float dedans = smoothstep(3.55, 3.3, abs(t));
	return 1.0 + dedans * (0.055 * smoothstep(0.45, 0.1, abs(voie - 0.78)) - 0.075 * smoothstep(0.42, 0.0, voie));
}

// Reprises, fissures colmatées et plaques. `plaques` = 0 là où la rue n'a pas de réseau dessous (cours, routes de campagne).
vec3 user_enrobe(vec3 c, float l, float t, float graine, float plaques, float pas, inout float rugosite) {
	float d;
	// tronçons refaits à des dates différentes : nuance d'ensemble et joint en travers
	float troncon = floor(l / 47.0);
	float bout = mod(l, 47.0);
	c *= 0.9 + 0.2 * hasard(vec2(troncon, graine + 71.0));
	c *= 1.0 - 0.3 * trait(min(bout, 47.0 - bout), 0.015, pas);
	// reprise : tranchée rebouchée d'un enrobé plus récent, joint de bitume autour ; en long ou en travers d'une voie
	float k = floor(l / 17.0);
	float h = hasard(vec2(k, graine));
	if (h > 0.4) {
		float h2 = hasard(vec2(k, graine + 5.0));
		float h3 = hasard(vec2(k, graine + 9.0));
		vec2 demi = h > 0.72 ? vec2(1.6 + 4.2 * h2, 0.42 + 0.25 * h3) : vec2(0.4 + 0.5 * h2, 1.62);
		vec2 q = vec2(mod(l, 17.0) - 6.2 - 4.6 * h3, t - (h2 > 0.5 ? 1.75 : -1.75) * (h > 0.72 ? 0.55 + h3 : 1.0));
		float dedans = plage(q, demi, pas, d);
		c *= 1.0 + dedans * (h3 > 0.6 ? 0.16 : -0.24);
		c *= 1.0 - 0.45 * trait(d, 0.022, pas);
	}
	if (pas < 0.12) {
		// fissures : une en travers de temps en temps, une en long qui erre près de l'axe ou du bord
		float fin = smoothstep(0.12, 0.04, pas);
		k = floor(l / 13.0);
		h = hasard(vec2(k, graine + 17.0));
		if (h > 0.5) {
			float x = mod(l, 13.0) - 6.5 - 5.0 * (h - 0.75) - 0.5 * onde(t * 1.1, h * 91.0) - 0.12 * onde(t * 6.0, h * 57.0);
			float arret = smoothstep(0.0, 0.5, (h > 0.8 ? 3.4 : 1.6 + 2.0 * h) - (h > 0.65 ? t : -t));
			c *= 1.0 - 0.4 * fin * arret * trait(abs(x), 0.012, pas);
		}
		k = floor(l / 31.0);
		h = hasard(vec2(k, graine + 29.0));
		if (h > 0.6) {
			float u = mod(l, 31.0);
			float x = t - (h > 0.87 ? 0.4 : h > 0.73 ? -2.7 : 2.55) - 0.5 * onde(l * 0.45, graine + 3.0) - 0.1 * onde(l * 3.7, graine + 4.0);
			c *= 1.0 - 0.38 * fin * smoothstep(1.0, 3.0, u) * smoothstep(31.0 * h, 31.0 * h - 3.0, u) * trait(abs(x), 0.012, pas);
		}
		// plaque d'égout en fonte : couronne, tampon à pavés
		k = floor(l / 37.0);
		h = hasard(vec2(k, graine + 41.0));
		if (plaques > 0.5 && h > 0.35) {
			vec2 q = vec2(mod(l, 37.0) - 18.0 - 20.0 * (h - 0.67), t - (h > 0.7 ? 1.2 : -1.05));
			d = length(q);
			float dedans = smoothstep(pas * 0.7, -pas * 0.7, d - 0.36);
			if (dedans > 0.0) {
				vec2 g = abs(fract(q * 9.0) - 0.5);
				float relief = mix(0.8, 0.62 + 0.4 * step(0.14, min(g.x, g.y)), smoothstep(0.03, 0.008, pas));
				float bord = trait(abs(d - 0.31), 0.012, pas);
				c = mix(c, vec3(0.05, 0.046, 0.043) * relief * (1.0 - 0.6 * bord), dedans);
				rugosite = mix(rugosite, 0.55, dedans);
			}
			c *= 1.0 - 0.4 * trait(abs(d - 0.38), 0.02, pas);
		}
	}
	return c;
}
