// Sol de la ville : chaussée (enrobé, marquages, passages piétons) et dalles des parcelles, dessinés en procédural
// d'après la position dans le monde. Rue principale le long de X (z = 0), rue transversale le long de Z (x = 0).
shader_type spatial;

uniform float demi_chaussee = 6.0;     // demi-largeur de la chaussée (m)
uniform float longueur_x = 160.0;      // la rue principale va de −longueur_x à +longueur_x
uniform float longueur_z = 120.0;
uniform vec4 cour_garage = vec4(22.0, -15.5, 46.0, -9.5);   // cour du garage (x0, z0, x1, z1) : béton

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

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_monde.xz;
	float ax = abs(p.x);
	float az = abs(p.y);
	bool rue_x = az < demi_chaussee && ax < longueur_x;
	bool rue_z = ax < demi_chaussee && az < longueur_z;
	float grain = bruit(p * 6.0) * 0.5 + bruit(p * 23.0) * 0.5;
	vec3 couleur;
	float rugosite = 0.95;
	if (rue_x || rue_z) {
		// enrobé : gris anthracite, grain fin, taches d'usure au milieu des voies
		couleur = vec3(0.12, 0.12, 0.13) + 0.035 * grain;
		couleur *= 0.92 + 0.12 * bruit(p * 0.15);
		bool blanc = false;
		bool carrefour = ax < demi_chaussee + 3.5 && az < demi_chaussee + 3.5;
		if (!carrefour) {
			// coordonnée le long de la rue (l) et en travers (t)
			float l = rue_x ? p.x : p.y;
			float t = rue_x ? p.y : p.x;
			float al = abs(l);
			// ligne médiane discontinue (3 m de trait, 3,5 m d'espace), continue à l'approche du carrefour
			if (abs(t) < 0.07) {
				blanc = al < 22.0 ? true : fract(l / 6.5) < 0.46;
			}
			// limite des places de stationnement (trait discontinu court)
			if (abs(abs(t) - 3.6) < 0.06 && al > 30.0) {
				blanc = fract(l / 2.0) < 0.5;
			}
			// passage piéton et ligne d'arrêt
			if (al > demi_chaussee + 4.0 && al < demi_chaussee + 7.0 && abs(t) < demi_chaussee - 0.5) {
				blanc = fract(t / 1.0 + 0.25) < 0.5;
			}
			if (al > demi_chaussee + 7.4 && al < demi_chaussee + 7.7 && t * sign(l) > 0.0 && abs(t) < demi_chaussee - 0.4) {
				blanc = true;
			}
		}
		if (blanc) {
			couleur = vec3(0.82, 0.82, 0.8) * (0.9 + 0.1 * grain);
			rugosite = 0.7;
		}
	} else if (p.x > cour_garage.x && p.x < cour_garage.z && p.y > cour_garage.y && p.y < cour_garage.w) {
		// cour du garage : béton clair avec joints
		couleur = vec3(0.52, 0.51, 0.48) * (0.92 + 0.08 * grain);
		vec2 j = fract(p / 4.0);
		if (j.x < 0.01 || j.y < 0.01) {
			couleur *= 0.7;
		}
	} else {
		// parcelles : dalles grises
		couleur = vec3(0.4, 0.39, 0.37) * (0.9 + 0.1 * grain);
		vec2 j = fract(p / 1.5);
		if (j.x < 0.02 || j.y < 0.02) {
			couleur *= 0.8;
		}
	}
	ALBEDO = couleur;
	ROUGHNESS = rugosite;
}
