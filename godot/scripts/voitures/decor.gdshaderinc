// Décor reflété par les voitures (peinture, chromes, jantes, vitres) : le ciel du jeu est uni, il ne donnerait aucun relief.
global uniform float voitures_jour;
global uniform float voitures_dedans;

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float hasard3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x), mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Décor vu dans la direction r depuis p. `flou` adoucit les bords (peinture mate, loin).
vec3 decor(vec3 r, vec3 p, float flou) {
	vec2 cap = r.xz / max(0.001, length(r.xz)) + (p.x + p.z) * 0.02;   // les façades glissent sur la carrosserie quand la voiture avance
	// dehors : ciel plus clair vers l'horizon, nuages, façades de hauteurs variées, chaussée
	float nuage = smoothstep(0.52, 0.8, bruit(r.xz / max(0.15, r.y) * 1.3 + p.xz * 0.01));
	vec3 ciel = mix(vec3(1.25, 1.32, 1.4), vec3(0.34, 0.54, 0.86), smoothstep(0.02, 0.75, r.y));
	ciel = mix(ciel, vec3(1.6), nuage * 0.65 * smoothstep(0.05, 0.3, r.y));
	// ligne de toits ondulée et sans marches : en marches, elle se casserait en dents de scie sur les petits arrondis
	float haut = 0.07 + 0.17 * bruit(cap * 2.3 + 5.0) + 0.04 * bruit(cap * 5.0 + 9.0);
	vec3 facade = mix(vec3(0.045, 0.047, 0.055), vec3(0.15, 0.148, 0.15), bruit(cap * 3.0 + 11.0));
	vec3 sol = mix(vec3(0.24, 0.243, 0.25), vec3(0.1, 0.1, 0.105), smoothstep(0.0, 0.8, -r.y));
	float bord = 0.03 + flou * 0.6;
	vec3 dehors = mix(mix(facade, ciel, smoothstep(haut - bord, haut + bord, r.y)), sol, smoothstep(bord, -bord, r.y));
	// garage : murs clairs, plafond sombre et rampes de néons
	float neon = smoothstep(0.045 + flou * 0.2, 0.015, abs(abs(r.x / max(0.2, r.y)) - 0.55)) * smoothstep(0.3, 0.5, r.y);
	vec3 garage = mix(vec3(0.17), mix(vec3(0.42, 0.41, 0.39), vec3(0.2), smoothstep(0.2, 0.6, r.y)), smoothstep(-bord, bord, r.y)) + vec3(1.6) * neon;
	return mix(dehors * mix(0.035, 1.0, voitures_jour), garage, voitures_dedans);
}
