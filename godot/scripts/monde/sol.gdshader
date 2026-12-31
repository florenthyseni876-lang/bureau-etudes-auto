// Sol de la ville (js/45b : sol, routes, marquages) dessiné en procédural d'après la position dans le monde :
// trois rues nord-sud (x = rues_x) et trois rues est-ouest (z = rues_z) de 14 m, lignes de rive, ligne médiane
// discontinue, passages piétons, lignes d'arrêt ; pelouses des îlots ; dalles de béton (cours, entrées des garages).
// Les trottoirs et les parvis sont des maillages (en relief), posés par Ville.
shader_type spatial;

#include "res://scripts/monde/enrobe.gdshaderinc"

uniform vec3 rues_x = vec3(-150.0, 0.0, 150.0);
uniform vec3 rues_z = vec3(-150.0, 0.0, 150.0);
uniform float demi_chaussee = 7.0;
uniform float etendue = 300.0;
uniform vec4 dalles[48];          // rectangles de béton (x0, z0, x1, z1)
uniform int nb_dalles = 0;
uniform bool usure = true;         // qualité Basse : sans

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

// Campagne : le sol est un damier irrégulier de prés, de chaumes et de friches (teinte multipliée à celle de l'herbe).
vec3 parcelle(vec2 p) {
	vec2 q = vec2(p.x * 0.985 - p.y * 0.174, p.x * 0.174 + p.y * 0.985) + 6.0 * vec2(bruit(p * 0.02), bruit(p * 0.02 + 31.0));
	float rang = floor(q.y / 92.0);
	float large = 96.0 + 58.0 * hash(vec2(rang, 4.0));
	float col = floor(q.x / large + hash(vec2(rang, 9.0)));
	vec2 d = vec2(fract(q.x / large + hash(vec2(rang, 9.0))) * large, fract(q.y / 92.0) * 92.0);
	float genre = hash(vec2(col, rang));
	float teinte = hash(vec2(rang, col + 7.0));
	vec3 c = mix(vec3(0.88, 0.94, 0.9), vec3(1.25, 1.12, 1.0), teinte);                       // pré
	if (genre > 0.8) {
		c = vec3(1.9, 1.3, 1.5) * (0.9 + 0.2 * teinte);                                          // chaume
	} else if (genre > 0.58) {
		// foin coupé : andains clairs, d'un sens ou de l'autre
		float u = (teinte > 0.5 ? d.x : d.y) / 5.5;
		c = vec3(1.32, 1.16, 1.1) * mix(1.0 + 0.17 * sin(u * 6.2832), 1.0, smoothstep(0.25, 0.6, fwidth(u)));
	} else if (genre > 0.42) {
		c = mix(vec3(0.72, 0.82, 0.8), vec3(1.5, 1.15, 0.9), smoothstep(0.35, 0.7, bruit(p * 0.09)));   // friche tachetée
	}
	// lisière plus haute et plus sombre entre deux parcelles
	float bord = min(min(d.x, large - d.x), min(d.y, 92.0 - d.y));
	return c * mix(0.62, 1.0, smoothstep(0.4, 1.9, bord));
}

// Les Pins (pelouses des pavillons) gardent leur gazon.
float hors_jardins(vec2 p) {
	return p.y > 1085.0 && p.y < 1795.0 && abs(p.x) < 355.0 ? 0.0 : 1.0;
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// distance (signée) au plus proche axe d'une liste de rues
float plus_proche(float v, vec3 axes, out float axe) {
	float d = v - axes.x;
	axe = axes.x;
	if (abs(v - axes.y) < abs(d)) { d = v - axes.y; axe = axes.y; }
	if (abs(v - axes.z) < abs(d)) { d = v - axes.z; axe = axes.z; }
	return d;
}

// marquage d'une rue : l = abscisse le long de la rue, t = position en travers (0 sur l'axe), dc = écart au carrefour
// le plus proche (l − axe de la rue croisée)
bool marquage(float l, float t, float dc) {
	float adc = abs(dc);
	float at = abs(t);
	if (adc < demi_chaussee) {
		return false;   // dans le carrefour
	}
	// passage piéton dans le prolongement des trottoirs de la rue croisée (bandes de 50 cm tous les mètres)
	if (adc > demi_chaussee && adc < demi_chaussee + 3.0 && at < 6.25) {
		return fract(t + 0.25) < 0.5;
	}
	// ligne d'arrêt (sur la voie qui arrive au carrefour)
	if (abs(adc - 10.9) < 0.225 && -t * sign(dc) > 0.35 && at < 6.25) {
		return true;
	}
	if (adc < 11.8) {
		return false;
	}
	// lignes de rive
	if (abs(at - 6.35) < 0.065) {
		return true;
	}
	// ligne médiane : traits de 3 m tous les 9 m
	if (at < 0.07) {
		return fract((l - 2.0) / 9.0) < 0.3333;
	}
	return false;
}

void fragment() {
	vec2 p = pos_monde.xz;
	vec2 fp = fwidth(p);
	float pas = max(fp.x, fp.y);
	float ax;
	float az;
	float dx = plus_proche(p.x, rues_x, ax);
	float dz = plus_proche(p.y, rues_z, az);
	bool dans_ville = abs(p.x) < etendue && abs(p.y) < etendue;
	bool rue_ns = abs(dx) < demi_chaussee && abs(p.y) < etendue;
	bool rue_eo = abs(dz) < demi_chaussee && abs(p.x) < etendue;
	float grain = bruit(p * 6.0) * 0.5 + bruit(p * 23.0) * 0.5;
	vec3 couleur;
	float rugosite = 0.95;
	float specul = 0.5;
	if (rue_ns || rue_eo) {
		// enrobé : gris anthracite, grain fin, taches d'usure au milieu des voies, rapiéçages
		couleur = vec3(0.074, 0.074, 0.08) + 0.026 * grain;
		couleur *= 0.9 + 0.14 * bruit(p * 0.15);
		if (usure) {
			if (rue_ns && rue_eo) {
				couleur = user_enrobe(couleur, p.x, dz, ax + az * 3.0, 1.0, pas, rugosite);
			} else {
				float l = rue_eo ? p.x : p.y;
				float t = rue_eo ? dz : dx;
				float dc = rue_eo ? p.x - ax : p.y - az;
				couleur *= roulement(t * 0.55);
				couleur = user_enrobe(couleur, l, t, rue_eo ? az + 11.0 : ax + 503.0, 1.0, pas, rugosite);
				// freinages : deux bandes de gomme avant la ligne d'arrêt
				float recul = abs(dc) - 11.2;
				if (recul > 0.0 && recul < 16.0 && -t * sign(dc) > 0.0) {
					float h = hasard(vec2(ax + sign(dc) * 7.0, az + (rue_eo ? 3.0 : 90.0)));
					float x = abs(abs(t) - 3.1 - 0.9 * (h - 0.5) - 0.012 * recul * (h - 0.5));
					float gomme = smoothstep(0.12 + pas, 0.04, abs(x - 0.76)) * smoothstep(0.0, 1.5, recul) * smoothstep(7.0 + 9.0 * h, 2.0, recul);
					couleur *= 1.0 - 0.3 * gomme * step(0.3, h);
				}
			}
		}
		bool blanc = false;
		if (rue_eo && !rue_ns) {
			blanc = marquage(p.x, dz, p.x - ax);
		} else if (rue_ns && !rue_eo) {
			blanc = marquage(p.y, dx, p.y - az);
		}
		if (blanc) {
			couleur = vec3(0.84, 0.84, 0.8) * (0.88 + 0.12 * grain);
			rugosite = 0.7;
		}
	} else {
		bool beton = false;
		for (int i = 0; i < nb_dalles; i++) {
			vec4 r = dalles[i];
			if (p.x > r.x && p.x < r.z && p.y > r.y && p.y < r.w) {
				beton = true;
			}
		}
		if (beton) {
			// béton clair avec joints tous les 4 m et traces sombres
			couleur = vec3(0.55, 0.54, 0.51) * (0.9 + 0.1 * grain);
			couleur *= 0.94 + 0.08 * bruit(p * 0.5);
			vec2 j = fract(p / 4.0);
			if (j.x < 0.01 || j.y < 0.01) {
				couleur *= 0.72;
			}
			rugosite = 0.9;
		} else {
			// pelouse : deux verts mêlés, touffes plus sombres, terre par endroits
			float b1 = bruit(p * 0.35);
			float b2 = bruit(p * 2.3);
			couleur = mix(vec3(0.13, 0.25, 0.05), vec3(0.20, 0.33, 0.08), b1);
			couleur *= 0.85 + 0.25 * b2;
			couleur = mix(couleur, vec3(0.25, 0.21, 0.12), smoothstep(0.78, 0.92, bruit(p * 0.6 + 17.0)) * 0.5);
			couleur *= 0.9 + 0.1 * grain;
			if (!dans_ville) {
				couleur *= 0.92;
				couleur = mix(couleur, couleur * parcelle(p), smoothstep(325.0, 380.0, max(abs(p.x), abs(p.y))) * hors_jardins(p));
			}
			specul = 0.2;
		}
	}
	ALBEDO = couleur;
	ROUGHNESS = rugosite;
	SPECULAR = specul;
}
