// Sol des ateliers : béton lissé, résine époxy ou carrelage (selon le garage), joints, taches d'huile (surtout sous les
// ponts et près de l'établi), rayures, traces de pneus et cadre de sécurité jaune et noir autour de chaque pont.
// Procédural, en coordonnées du GARAGE (repère local : x le long de la façade, z de la porte vers le fond).
shader_type spatial;

uniform vec4 ponts[4];            // centres des ponts (x, z) ; z,w inutilisés
uniform int nb_ponts = 1;
uniform vec2 etabli = vec2(0.0, 18.0);
uniform vec3 teinte = vec3(0.66, 0.66, 0.66);
uniform int matiere = 0;          // 0 béton, 1 résine époxy, 2 carrelage
uniform float salete = 1.0;       // 0 garage impeccable … 1 atelier de quartier

varying vec3 pos_monde;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * bruit(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// taches : disques flous dans une grille irrégulière ; densité réglée par la zone
float taches(vec2 p, float taille, float densite) {
	vec2 c = floor(p / taille);
	float t = 0.0;
	for (int dx = -1; dx <= 1; dx++) {
		for (int dz = -1; dz <= 1; dz++) {
			vec2 cell = c + vec2(float(dx), float(dz));
			float h = hash(cell);
			if (h < densite) {
				vec2 centre = (cell + vec2(hash(cell + 7.3), hash(cell + 3.1))) * taille;
				float r = taille * (0.15 + 0.35 * hash(cell + 1.7));
				float d = length((p - centre) * vec2(1.0, 0.7 + 0.6 * hash(cell + 5.0)));
				t = max(t, (1.0 - smoothstep(r * 0.4, r, d)) * (0.5 + 0.5 * hash(cell + 9.0)));
			}
		}
	}
	return t;
}

void vertex() {
	pos_monde = VERTEX;   // maillage fusionné dans le repère du garage
}

void fragment() {
	vec2 p = pos_monde.xz;
	float m = fbm(p * 0.35);
	float g = bruit(p * 18.0);
	vec3 couleur;
	float rugosite;
	if (matiere == 2) {
		// grands carreaux de 60 cm, joints fins
		vec2 c = p / 0.6;
		vec2 f = abs(fract(c) - 0.5) * 0.6;
		float id = hash(floor(c));
		couleur = teinte * (0.93 + 0.07 * id) * (0.97 + 0.03 * m);
		couleur *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.006, min(f.x, f.y) - 0.292));
		rugosite = 0.22;
	} else if (matiere == 1) {
		// résine : teinte unie, légèrement brillante, petites nuances
		couleur = teinte * (0.94 + 0.06 * m) * (0.98 + 0.03 * g);
		rugosite = 0.3 + 0.1 * m;
	} else {
		couleur = mix(vec3(0.33, 0.32, 0.3), vec3(0.43, 0.42, 0.39), m) * (0.92 + 0.1 * g) * (teinte / 0.66);
		rugosite = 0.62 + 0.15 * m;
		vec2 j = abs(fract(p / 4.0 + 0.5) - 0.5) * 4.0;
		float joint = 1.0 - smoothstep(0.0, 0.025, min(j.x, j.y));
		couleur *= 1.0 - 0.45 * joint;
	}
	// taches d'huile : sous les ponts et devant l'établi
	float pres = 0.0;
	float cadre_n = 0.0;
	float roue = 0.0;
	for (int i = 0; i < nb_ponts; i++) {
		vec2 c = ponts[i].xy;
		pres = max(pres, 1.0 - smoothstep(1.5, 5.0, length((p - c) * vec2(1.0, 0.6))));
		// cadre de sécurité : bandes de 16 cm à ±2,75 m (travers) et ±2,9 m (long), hachures jaunes et noires
		vec2 d = abs(p - c);
		bool bande = (abs(d.x - 2.75) < 0.08 && d.y < 2.98) || (abs(d.y - 2.9) < 0.08 && d.x < 2.83);
		if (bande) {
			cadre_n = fract((p.x + p.y) * 2.2) < 0.5 ? 1.0 : 2.0;
		}
		roue = max(roue, (1.0 - smoothstep(0.1, 0.35, abs(d.x - 0.77))) * step(p.y, c.y));
	}
	float pres_etabli = 1.0 - smoothstep(0.5, 2.5, length(p - etabli));
	float densite = (0.03 + 0.5 * max(pres, pres_etabli * 0.8)) * salete;
	float huile = taches(p, 0.9, densite) * (0.55 + 0.45 * fbm(p * 3.0));
	couleur = mix(couleur, vec3(0.16, 0.14, 0.12), huile * 0.75);
	rugosite = mix(rugosite, 0.18, huile);
	// traces de pneus sombres dans l'axe des ponts, rayures fines
	couleur *= 1.0 - 0.16 * salete * roue * (0.4 + 0.6 * fbm(p * vec2(1.0, 0.2)));
	float rayure = smoothstep(0.985, 1.0, bruit(vec2(p.x * 40.0 + p.y * 3.0, p.y * 0.7)));
	couleur *= 1.0 - 0.12 * rayure * salete;
	if (cadre_n > 0.5) {
		float usure = fbm(p * 9.0);
		if (usure < 0.8 + 0.2 * (1.0 - salete)) {
			couleur = cadre_n > 1.5 ? vec3(0.06, 0.06, 0.06) : mix(vec3(0.9, 0.7, 0.08), vec3(0.75, 0.58, 0.1), g);
			rugosite = 0.5;
		}
	}
	ALBEDO = couleur;
	ROUGHNESS = rugosite;
	SPECULAR = 0.45;
}
