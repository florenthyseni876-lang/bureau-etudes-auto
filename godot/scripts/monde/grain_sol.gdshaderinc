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
