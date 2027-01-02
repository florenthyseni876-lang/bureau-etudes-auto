// Ce qu'on voit d'un sol de terre ou d'herbe à moins de dix mètres : brins, épis, mottes. Partagé par les pelouses (pelouse.gdshaderinc),
// les champs, les talus et le relief. Tout se fond dans sa moyenne avant d'être plus fin qu'un pixel : rien ne scintille.

float gs_hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float gs_bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(gs_hasard(i), gs_hasard(i + vec2(1, 0)), f.x), mix(gs_hasard(i + vec2(0, 1)), gs_hasard(i + vec2(1, 1)), f.x), f.y);
}

// 1 tout près, 0 dès qu'un pixel couvre plusieurs centimètres
float gs_pres(float pixel) {
	return 1.0 - smoothstep(0.012, 0.05, pixel);
}

// Herbe : brins couchés par plaques. Facteur de la couleur, 1 en moyenne.
float gs_brins(vec2 p, float pres) {
	float sens = gs_bruit(p * 0.9) * 6.2832;
	vec2 q = vec2(p.x * cos(sens) - p.y * sin(sens), p.x * sin(sens) + p.y * cos(sens));
	return 1.0 + (gs_bruit(vec2(q.x * 16.0, q.y * 70.0)) * 0.6 + gs_bruit(p * vec2(34.0, 31.0)) * 0.4 - 0.5) * 0.62 * pres;
}

// Nuances d'un grand pré vu de haut : plaques plus hautes et plus sombres, plaques sèches.
vec3 gs_plaques(vec3 c, vec2 p) {
	c *= mix(1.0, 0.72, smoothstep(0.52, 0.78, gs_bruit(p * 0.16) * 0.65 + gs_bruit(p * 0.7) * 0.35));
	return mix(c, c * vec3(1.35, 1.08, 0.9), 0.7 * smoothstep(0.55, 0.85, gs_bruit(p * 0.085 + 40.0)));
}

// Campagne : le sol est un damier irrégulier de prés, de chaumes et de friches (teinte multipliée à celle de l'herbe).
vec3 parcelle(vec2 p) {
	vec2 q = vec2(p.x * 0.985 - p.y * 0.174, p.x * 0.174 + p.y * 0.985) + 6.0 * vec2(gs_bruit(p * 0.02), gs_bruit(p * 0.02 + 31.0));
	float rang = floor(q.y / 92.0);
	float large = 96.0 + 58.0 * gs_hasard(vec2(rang, 4.0));
	float col = floor(q.x / large + gs_hasard(vec2(rang, 9.0)));
	vec2 d = vec2(fract(q.x / large + gs_hasard(vec2(rang, 9.0))) * large, fract(q.y / 92.0) * 92.0);
	float genre = gs_hasard(vec2(col, rang));
	float teinte = gs_hasard(vec2(rang, col + 7.0));
	vec3 c = mix(vec3(0.88, 0.94, 0.9), vec3(1.25, 1.12, 1.0), teinte);                       // pré
	if (genre > 0.8) {
		c = vec3(1.9, 1.3, 1.5) * (0.9 + 0.2 * teinte);                                          // chaume
	} else if (genre > 0.58) {
		// foin coupé : andains clairs, d'un sens ou de l'autre
		float u = (teinte > 0.5 ? d.x : d.y) / 5.5;
		c = vec3(1.32, 1.16, 1.1) * mix(1.0 + 0.17 * sin(u * 6.2832), 1.0, smoothstep(0.25, 0.6, fwidth(u)));
	} else if (genre > 0.42) {
		c = mix(vec3(0.72, 0.82, 0.8), vec3(1.5, 1.15, 0.9), smoothstep(0.35, 0.7, gs_bruit(p * 0.09)));   // friche tachetée
	}
	// lisière plus haute et plus sombre entre deux parcelles
	float bord = min(min(d.x, large - d.x), min(d.y, 92.0 - d.y));
	return c * mix(0.62, 1.0, smoothstep(0.4, 1.9, bord));
}
