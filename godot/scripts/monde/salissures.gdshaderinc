// Vieillissement des murs, commun aux immeubles (facade.gdshader) et aux garages (mur_exterieur.gdshader).
// s = abscisse le long du mur, h = hauteur (m), haut = hauteur du mur, pas = taille d'un pixel sur le mur (m), graine = une par mur.

float s_hasard(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float s_onde(float x, float graine) {
	float i = floor(x);
	float f = fract(x);
	return mix(s_hasard(vec2(i, graine)), s_hasard(vec2(i + 1.0, graine)), f * f * (3.0 - 2.0 * f));
}

// Coulures sous la corniche, éclaboussures et mousse au pied, nuance lente d'un bout à l'autre.
vec3 user_salir(vec3 c, float s, float h, float haut, float graine) {
	float sous = max(haut - h, 0.0);
	// deux largeurs de coulures ; chacune descend plus ou moins bas
	float a = s_onde(s * 1.7, graine);
	float b = s_onde(s * 5.3, graine + 3.0);
	float longue = 0.6 + 4.2 * a * a;
	float coulure = smoothstep(0.45, 0.95, a * 0.62 + b * 0.38) * smoothstep(longue, longue * 0.15, sous);
	float voile = 0.5 * smoothstep(1.1, 0.0, sous);
	c *= 1.0 - 0.26 * coulure - 0.1 * voile;
	float pied = 0.35 + 0.75 * s_onde(s * 0.9, graine + 7.0) + 0.2 * s_onde(s * 6.1, graine + 9.0);
	float bas = smoothstep(pied, pied * 0.2, h);
	c = mix(c, c * vec3(0.72, 0.74, 0.64), bas * 0.75);
	return c * (0.955 + 0.09 * s_onde(s * 0.21, graine + 11.0));
}

// Mur sans fenêtre : joints creux tous les 6 m environ, descente d'eau, grille d'aération.
vec3 user_equiper(vec3 c, float s, float h, float haut, float pas, float graine, inout float rugosite, inout float metal) {
	float net = smoothstep(0.09, 0.03, pas);
	float x = abs(mod(s + 1.3, 6.2) - 3.1);
	c *= 1.0 - 0.32 * net * smoothstep(0.012 + pas * 0.7, 0.008, x);
	// descente d'eau peinte : cylindre éclairé d'un côté, ombre portée de l'autre, collier tous les 2 m
	float k = floor(s / 12.4);
	float u = mod(s, 12.4) - 9.3 - 0.9 * s_hasard(vec2(k, graine + 21.0));
	float tuyau = smoothstep(0.055 + pas * 0.6, 0.055 - pas * 0.6, abs(u));
	float ombre = smoothstep(0.2, 0.05, u) * step(0.0, u) * (1.0 - tuyau);
	float collier = step(abs(mod(h, 2.0) - 1.0), 0.03);
	c *= 1.0 - 0.3 * ombre * net;
	vec3 zinc = vec3(0.3, 0.31, 0.32) * (0.72 + 0.5 * sqrt(max(0.0, 1.0 - u * u / 0.0032))) * (1.0 - 0.3 * collier);
	tuyau *= step(0.12, h);
	c = mix(c, zinc, tuyau * 0.95);
	rugosite = mix(rugosite, 0.5, tuyau);
	metal = mix(metal, 0.35, tuyau);
	// grille d'aération : cadre et lames
	float j = floor((s + 5.0) / 7.7);
	float d = s_hasard(vec2(j, graine + 31.0));
	if (d > 0.4 && haut > 2.6) {
		vec2 q = vec2(mod(s + 5.0, 7.7) - 2.6 - 2.4 * d, h - (d > 0.72 ? 0.5 : min(2.35, haut - 0.9)));
		vec2 demi = vec2(0.3, 0.17);
		vec2 e = abs(q) - demi;
		float dedans = smoothstep(pas * 0.6, -pas * 0.6, max(e.x, e.y));
		float lame = mix(0.55, smoothstep(0.0, 0.7, fract(q.y / 0.055)), net);
		float cadre = smoothstep(-0.03 - pas * 0.5, -0.03 + pas * 0.5, max(e.x, e.y));
		c = mix(c, mix(vec3(0.05) + 0.24 * lame, vec3(0.34), cadre), dedans);
		// la crasse coule sous la grille
		c *= 1.0 - 0.22 * (1.0 - dedans) * smoothstep(0.32, 0.18, abs(q.x)) * step(q.y, -0.1) * smoothstep(-1.0, -0.15, q.y);
	}
	return c;
}
