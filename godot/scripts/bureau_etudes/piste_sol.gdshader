// Sol de la piste d'essai : route qui défile sous une voiture immobile, marquage, bordures et bas-côtés.
shader_type spatial;

uniform float avance = 0.0;                       // distance parcourue (m)
uniform vec3 route : source_color = vec3(0.07);
uniform vec3 terrain : source_color = vec3(0.2, 0.35, 0.12);
uniform vec3 bord : source_color = vec3(0.6, 0.5, 0.35);
uniform vec3 ligne : source_color = vec3(0.9);
uniform bool vibreurs = false;                    // bordures rouges et blanches
uniform float pas_lampes = 0.0;                   // distance entre lampadaires allumés, 0 = aucun

const float GAUCHE = 5.4;                         // la voiture roule à droite : la route va de −1,9 à 5,4 m
const float DROITE = -1.9;
const float AXE = 1.75;

varying vec3 p;

float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }

float bruit(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float bande(float x, float centre, float demi) {
	float a = max(fwidth(x), 0.002);
	return 1.0 - smoothstep(demi - a, demi + a, abs(x - centre));
}

void fragment() {
	vec2 q = vec2(p.x, p.z + avance);
	float loin = clamp(fwidth(q.y) * 2.0, 0.0, 1.0);
	float herbe = mix(0.55 * bruit(q * 0.35) + 0.45 * bruit(q * vec2(5.0, 4.0)), 0.5, loin);
	vec3 c = terrain * (0.6 + 0.8 * herbe);
	ROUGHNESS = 0.95;
	float sur_route = smoothstep(DROITE - 0.02, DROITE + 0.02, p.x) * (1.0 - smoothstep(GAUCHE - 0.02, GAUCHE + 0.02, p.x));
	// accotement, ou vibreurs
	float hors = max(DROITE - p.x, p.x - GAUCHE);
	float acc = 1.0 - smoothstep(0.8, 0.95, hors);
	vec3 cb = bord * (0.8 + 0.4 * mix(bruit(q * 14.0), 0.5, loin));
	if (vibreurs) {
		cb = mix(mix(vec3(0.55, 0.02, 0.02), vec3(0.85), step(0.5, fract(q.y / 4.0))), vec3(0.6, 0.25, 0.24), smoothstep(1.0, 3.0, fwidth(q.y)));
	}
	c = mix(c, cb, acc);
	// enrobé, traces de pneus plus sombres, marquage
	float grain = mix(bruit(q * 40.0), 0.5, clamp(loin * 6.0, 0.0, 1.0));
	vec3 r = route * (0.8 + 0.4 * grain) * (0.9 + 0.2 * mix(bruit(q * vec2(0.8, 0.12)), 0.5, loin));
	r *= 1.0 - 0.14 * (bande(p.x, 0.72, 0.16) + bande(p.x, -0.72, 0.16));
	float dl = max(fwidth(q.y), 0.01);
	float tiret = mix(smoothstep(0.0, dl, fract(q.y / 20.0) * 20.0) * (1.0 - smoothstep(12.0 - dl, 12.0, fract(q.y / 20.0) * 20.0)), 0.6, smoothstep(4.0, 9.0, dl));
	float m = bande(p.x, AXE, 0.06) * tiret + bande(p.x, DROITE + 0.18, 0.07) + bande(p.x, GAUCHE - 0.18, 0.07);
	r = mix(r, ligne * (0.75 + 0.25 * grain), clamp(m, 0.0, 1.0) * 0.9);
	c = mix(c, r, sur_route);
	ROUGHNESS = mix(ROUGHNESS, 0.82, sur_route);
	if (pas_lampes > 0.0) {
		float dz = (fract(q.y / pas_lampes + 0.5) - 0.5) * pas_lampes;
		EMISSION = c * vec3(1.0, 0.75, 0.42) * 9.0 * exp(-(dz * dz / 90.0 + (p.x + 1.0) * (p.x + 1.0) / 50.0));
	}
	ALBEDO = c;
}
