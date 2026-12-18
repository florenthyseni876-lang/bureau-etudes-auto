// Murs intérieurs des ateliers (js/45c : lambris, liseré, haut des murs) : lambris peint ou carrelage en bas, liseré de la
// couleur du garage, peinture au-dessus avec un léger voile de saleté qui monte du sol. Procédural, en coordonnées du garage.
shader_type spatial;

uniform float haut_lambris = 1.3;
uniform vec3 couleur_lambris = vec3(0.34, 0.41, 0.49);
uniform vec3 couleur_haut = vec3(0.86, 0.85, 0.79);
uniform vec3 couleur_lisere = vec3(0.91, 0.42, 0.11);
uniform bool carrelage = false;   // carreaux de 20 cm au lieu d'un lambris peint
uniform float salete = 1.0;

varying vec3 pos_local;
varying vec3 normale_locale;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	pos_local = VERTEX;   // maillage fusionné dans le repère du garage
	normale_locale = NORMAL;
}

void fragment() {
	float s = abs(normale_locale.x) > 0.5 ? pos_local.z : pos_local.x;
	float h = pos_local.y;
	vec3 couleur;
	float rugosite;
	if (abs(normale_locale.y) > 0.5) {
		couleur = couleur_haut * 0.8;
		rugosite = 0.9;
	} else if (h < haut_lambris) {
		if (carrelage) {
			vec2 c = vec2(s, h) / 0.2;
			vec2 f = fract(c);
			float joint = 1.0 - smoothstep(0.03, 0.06, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
			float id = hash(floor(c));
			couleur = mix(vec3(0.78, 0.78, 0.75), vec3(0.7, 0.7, 0.67), id);
			couleur = mix(couleur, couleur * vec3(0.8, 0.75, 0.68), step(0.93, id) * 0.6 * salete);
			couleur = mix(couleur, vec3(0.45, 0.45, 0.44), joint);
			rugosite = mix(0.15, 0.8, joint);
		} else {
			// lambris peint (panneaux de 1,2 m, légèrement satiné)
			float f = fract(s / 1.2);
			couleur = couleur_lambris * (0.94 + 0.06 * bruit(vec2(s * 2.0, h * 2.0)));
			couleur *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.015, min(f, 1.0 - f)));
			rugosite = 0.45;
		}
		couleur *= 1.0 - 0.25 * salete * (1.0 - smoothstep(0.0, 0.35, h)) * (0.6 + 0.4 * bruit(vec2(s * 3.0, h)));
	} else if (h < haut_lambris + 0.12) {
		couleur = couleur_lisere;
		rugosite = 0.4;
	} else {
		float n = bruit(vec2(s * 0.8, h * 0.8)) * 0.6 + bruit(vec2(s * 4.0, h * 4.0)) * 0.4;
		couleur = couleur_haut * (0.94 + 0.08 * n);
		couleur *= 1.0 - 0.08 * salete * (1.0 - smoothstep(haut_lambris, 2.6, h));
		rugosite = 0.92;
	}
	ALBEDO = couleur;
	ROUGHNESS = rugosite;
}
