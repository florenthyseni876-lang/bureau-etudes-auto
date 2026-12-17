// Sol de l'atelier : béton lissé, nuancé, avec joints de dilatation, taches d'huile (surtout sous le pont et près de l'établi),
// rayures et marquage jaune de l'aire du pont, usé par les roues. Tout est procédural (coordonnées du monde).
shader_type spatial;

uniform vec4 aire_pont = vec4(25.2, -30.5, 31.2, -21.9);   // rectangle du marquage jaune (x0, z0, x1, z1)
uniform vec2 centre_pont = vec2(28.2, -26.2);
uniform vec2 etabli = vec2(23.0, -24.0);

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
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_monde.xz;
	// béton : gris chaud, marbrures larges et grain fin
	float m = fbm(p * 0.35);
	float g = bruit(p * 18.0);
	vec3 couleur = mix(vec3(0.33, 0.32, 0.3), vec3(0.43, 0.42, 0.39), m) * (0.92 + 0.1 * g);
	float rugosite = 0.62 + 0.15 * m;
	// joints de dilatation (dalles de 4 m), légèrement encrassés
	vec2 j = abs(fract(p / 4.0 + 0.5) - 0.5) * 4.0;
	float joint = 1.0 - smoothstep(0.0, 0.025, min(j.x, j.y));
	couleur *= 1.0 - 0.45 * joint;
	// taches d'huile : nombreuses sous le pont et devant l'établi, rares ailleurs
	float pres_pont = 1.0 - smoothstep(1.5, 5.0, length((p - centre_pont) * vec2(1.0, 0.6)));
	float pres_etabli = 1.0 - smoothstep(0.5, 2.5, length(p - etabli));
	float densite = 0.06 + 0.5 * max(pres_pont, pres_etabli * 0.8);
	float huile = taches(p, 0.9, densite) * (0.55 + 0.45 * fbm(p * 3.0));
	couleur = mix(couleur, vec3(0.16, 0.14, 0.12), huile * 0.75);
	rugosite = mix(rugosite, 0.18, huile);   // l'huile brille
	// traces de pneus sombres sur l'axe d'entrée
	float trace = (1.0 - smoothstep(0.1, 0.35, abs(abs(p.x - centre_pont.x) - 0.77))) * step(p.y, -16.0) * (0.4 + 0.6 * fbm(p * vec2(1.0, 0.2)));
	couleur *= 1.0 - 0.18 * trace;
	// rayures fines
	float rayure = smoothstep(0.985, 1.0, bruit(vec2(p.x * 40.0 + p.y * 3.0, p.y * 0.7)));
	couleur *= 1.0 - 0.15 * rayure;
	// marquage jaune de l'aire du pont, usé (écaillé là où passent les roues)
	float l = 0.12;
	bool dedans = p.x > aire_pont.x - l * 0.5 && p.x < aire_pont.z + l * 0.5 && p.y > aire_pont.y - l * 0.5 && p.y < aire_pont.w + l * 0.5;
	float bord = min(min(abs(p.x - aire_pont.x), abs(p.x - aire_pont.z)), min(abs(p.y - aire_pont.y), abs(p.y - aire_pont.w)));
	if (dedans && bord < l * 0.5) {
		float usure = fbm(p * 9.0) + 0.35 * (1.0 - smoothstep(0.2, 0.6, abs(abs(p.x - centre_pont.x) - 0.77)));
		if (usure < 0.78) {
			couleur = mix(vec3(0.85, 0.66, 0.1), vec3(0.7, 0.55, 0.12), g);
			rugosite = 0.55;
		}
	}
	ALBEDO = couleur;
	ROUGHNESS = rugosite;
	SPECULAR = 0.4;
}
